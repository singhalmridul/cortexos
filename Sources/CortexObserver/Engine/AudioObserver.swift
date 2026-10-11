import Foundation
import AVFoundation
import Speech
import CortexCore

public protocol AudioObserverDelegate: AnyObject, Sendable {
    func didTranscribeSpeech(source: String, text: String, isRedacted: Bool)
}

public final class AudioObserver: @unchecked Sendable {
    public static let shared = AudioObserver()
    public weak var delegate: AudioObserverDelegate?
    
    private var speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var audioEngine: AVAudioEngine?
    
    private var isRecording = false
    private let lock = NSLock()
    private var speechDebounceTimer: Timer?
    private var currentSpokenBuffer = ""
    private let privacy = PrivacyFilter.shared
    
    private init() {}
    
    public func start() {
        lock.lock()
        defer { lock.unlock() }
        
        guard !isRecording else { return }
        
        // Guard against macOS TCC crash if running as raw CLI without an .app bundle Info.plist
        guard Bundle.main.object(forInfoDictionaryKey: "NSSpeechRecognitionUsageDescription") != nil,
              Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil else {
            print("ℹ️ [AudioObserver] Running as standalone CLI binary. Speech recognition requires an .app bundle.")
            return
        }
        
        // 1. Check microphone permission safely
        if #available(macOS 14.0, *) {
            let recordPermission = AVAudioApplication.shared.recordPermission
            if recordPermission != .granted {
                print("ℹ️ [AudioObserver] Microphone permission pending or not yet granted. Requesting...")
                AVAudioApplication.requestRecordPermission { [weak self] granted in
                    if granted {
                        self?.requestSpeechAuthorizationAndStart()
                    } else {
                        print("⚠️ [AudioObserver] Microphone permission denied. Speech observation inactive.")
                    }
                }
                return
            }
        }
        
        requestSpeechAuthorizationAndStart()
    }
    
    private func requestSpeechAuthorizationAndStart() {
        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            guard authStatus == .authorized else {
                print("⚠️ [AudioObserver] Speech Recognition permission not authorized (status: \(authStatus.rawValue)).")
                return
            }
            
            DispatchQueue.main.async {
                self?.startAudioStream()
            }
        }
    }
    
    private func startAudioStream() {
        if self.speechRecognizer == nil {
            self.speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
        }
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            print("ℹ️ [AudioObserver] SFSpeechRecognizer initializing or unavailable.")
            return
        }
        
        let engine = AVAudioEngine()
        self.audioEngine = engine
        let node = engine.inputNode
        let recordingFormat = node.outputFormat(forBus: 0)
        
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let request = recognitionRequest else { return }
        
        // On-device speech recognition via Apple Neural Engine
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }
        request.shouldReportPartialResults = true
        
        recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }
            
            if let result = result {
                let transcription = result.bestTranscription.formattedString
                self.handlePartialSpeech(transcription)
            }
            
            if error != nil || (result?.isFinal ?? false) {
                self.flushSpokenBuffer()
            }
        }
        
        node.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { [weak self] (buffer, _) in
            self?.recognitionRequest?.append(buffer)
        }
        
        do {
            engine.prepare()
            try engine.start()
            isRecording = true
            print("🎙️ [AudioObserver] Real-time audio & speech transcription active (On-Device Neural Engine).")
        } catch {
            print("⚠️ [AudioObserver] Failed to start audio engine: \(error.localizedDescription)")
        }
    }
    
    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        
        guard isRecording, let engine = audioEngine else { return }
        isRecording = false
        
        flushSpokenBuffer()
        
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        self.audioEngine = nil
    }
    
    private func handlePartialSpeech(_ text: String) {
        lock.lock()
        defer { lock.unlock() }
        
        currentSpokenBuffer = text
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.speechDebounceTimer?.invalidate()
            self.speechDebounceTimer = Timer.scheduledTimer(withTimeInterval: 1.8, repeats: false) { [weak self] _ in
                self?.flushSpokenBuffer()
            }
        }
    }
    
    private func flushSpokenBuffer() {
        lock.lock()
        defer { lock.unlock() }
        
        let text = currentSpokenBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        currentSpokenBuffer = ""
        speechDebounceTimer?.invalidate()
        speechDebounceTimer = nil
        
        let (sanitized, wasRedacted) = privacy.sanitizeText(text)
        delegate?.didTranscribeSpeech(source: "Microphone & Speakers", text: sanitized, isRedacted: wasRedacted)
    }
}
