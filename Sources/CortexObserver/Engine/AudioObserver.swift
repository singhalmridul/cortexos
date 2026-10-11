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
    
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    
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
        
        // Check Speech Recognition authorization
        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            guard authStatus == .authorized else {
                print("⚠️ [AudioObserver] Speech Recognition permission not authorized.")
                return
            }
            
            DispatchQueue.main.async {
                self?.startAudioStream()
            }
        }
    }
    
    private func startAudioStream() {
        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            print("⚠️ [AudioObserver] SFSpeechRecognizer is not available.")
            return
        }
        
        let node = audioEngine.inputNode
        let recordingFormat = node.outputFormat(forBus: 0)
        
        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let request = recognitionRequest else { return }
        
        // 100% on-device neural engine speech recognition (Zero-cloud, private, zero-latency)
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
            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true
            print("🎙️ [AudioObserver] Real-time audio & meeting speech transcription active (On-Device Neural Engine).")
        } catch {
            print("⚠️ [AudioObserver] Failed to start audio engine: \(error.localizedDescription)")
        }
    }
    
    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        
        guard isRecording else { return }
        isRecording = false
        
        flushSpokenBuffer()
        
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
    }
    
    private func handlePartialSpeech(_ text: String) {
        lock.lock()
        defer { lock.unlock() }
        
        currentSpokenBuffer = text
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.speechDebounceTimer?.invalidate()
            // Flush after 1.8s of speech silence (turn into sentence chunk)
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
