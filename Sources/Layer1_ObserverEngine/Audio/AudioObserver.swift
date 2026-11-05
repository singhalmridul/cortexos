import Foundation
import AVFoundation
import ScreenCaptureKit
import CortexCore

public protocol AudioObserverDelegate: AnyObject, Sendable {
    func didTranscribeSpeech(source: String, text: String, isRedacted: Bool)
}

/// Central Audio Observer in Layer 1 that coordinates:
/// 1. Microphone capture gated on-demand (only when mic is in use by meeting/recording, or explicitly on)
/// 2. System audio capture (YouTube / meeting speaker sound via `ScreenCaptureKit`)
/// 3. Voice Activity Detection & chunking (via `VoiceActivityStream`)
/// 4. On-device multilingual speech-to-text (via `WhisperTranscriber`)
public final class AudioObserver: @unchecked Sendable {
    public static let shared = AudioObserver()
    public weak var delegate: AudioObserverDelegate?
    
    private let lock = NSRecursiveLock()
    private var isRunning = false
    private let privacy = PrivacyFilter.shared
    
    // MARK: - Whisper Engine & Processing
    private let transcriber: WhisperTranscriber
    private let targetAudioFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 16000, channels: 1, interleaved: false)!
    
    // MARK: - Microphone In-Use & Gating
    private let micDetector = MicrophoneUsageDetector.shared
    private var audioEngine: AVAudioEngine?
    private let micResampler: AudioResampler
    private let micVADStream: VoiceActivityStream
    private var isMicEngineActive = false
    
    // MARK: - System Audio Pipeline (YouTube / Meetings / Speakers via ScreenCaptureKit)
    private var systemCaptureStream: SCStream?
    private var systemStreamSink: SystemAudioStreamSink?
    private let systemResampler: AudioResampler
    private let systemVADStream: VoiceActivityStream
    private var isSystemStreamActive = false
    private let systemAudioQueue = DispatchQueue(label: "com.cortex.systemAudioQueue", qos: .userInitiated)
    
    private init() {
        let config = CortexConfig.load()
        let model = config.resolvedWhisperModel
        let lang = config.resolvedAudioLocale == "auto" ? nil : config.resolvedAudioLocale
        
        self.transcriber = WhisperTranscriber(modelName: model, language: lang)
        self.micResampler = AudioResampler(targetFormat: targetAudioFormat)
        self.systemResampler = AudioResampler(targetFormat: targetAudioFormat)
        
        // Microphone VAD: Sensitivity threshold ~0.026 (human speech is ~0.035-0.10, fan/room noise ~0.010-0.018), silence pause ~1.0s
        self.micVADStream = VoiceActivityStream(
            sourceName: "Microphone (User)",
            rmsThreshold: 0.026,
            silenceTimeoutSeconds: 1.0,
            maxDurationSeconds: 8.0
        )
        
        // System Audio VAD: Sensitivity threshold ~0.003 (system audio is clean digital), silence pause ~1.2s
        self.systemVADStream = VoiceActivityStream(
            sourceName: "System Audio (YouTube / Meet)",
            rmsThreshold: 0.003,
            silenceTimeoutSeconds: 1.2,
            maxDurationSeconds: 8.0
        )
        
        // Wire speech callbacks
        self.micVADStream.onSpeechUtteranceDetected = { [weak self] samples in
            self?.processSpeechChunk(source: "Microphone (User)", samples: samples)
        }
        
        self.systemVADStream.onSpeechUtteranceDetected = { [weak self] samples in
            self?.processSpeechChunk(source: "System Audio (YouTube / Meet)", samples: samples)
        }
        
        // Wire microphone in-use change listener
        self.micDetector.onUsageStateChanged = { [weak self] inUse in
            guard let self = self else { return }
            self.handleMicrophoneUsageChanged(inUse: inUse)
        }
    }
    
    public var isMicrophoneTranscribingAllowed: Bool {
        let mode = CortexConfig.load().resolvedMicTranscriptionMode
        switch mode {
        case "always_on":
            return true
        case "off":
            return false
        default: // "when_in_use" (Default)
            return micDetector.isMicrophoneInUse
        }
    }
    
    public func setMicrophoneExplicitlyOn(_ on: Bool) {
        micDetector.setExplicitlyActive(on)
    }
    
    public func start() {
        lock.lock()
        guard !isRunning else {
            lock.unlock()
            return
        }
        isRunning = true
        lock.unlock()
        
        print("🧠 [AudioObserver] Initializing On-Demand Whisper Speech Transcription...")
        
        // 1. Pre-warm WhisperKit in background
        Task {
            await transcriber.initializeIfNeeded()
        }
        
        // 2. Start System Audio Capture (ScreenCaptureKit - transcribes whenever sound is played on system)
        startSystemAudioCapture()
        
        // 3. Start Microphone In-Use Hardware & Meeting Detector
        micDetector.start()
        
        // 4. Start Microphone capture only if currently in-use or explicitly allowed
        if isMicrophoneTranscribingAllowed {
            print("🎙️ [AudioObserver] Microphone is currently in use. Activating user voice transcription.")
            startMicrophoneCapture()
        } else {
            print("💤 [AudioObserver] Microphone is idle (no meeting or audio recording active). Mic transcription will auto-engage when mic turns on.")
        }
    }
    
    private func handleMicrophoneUsageChanged(inUse: Bool) {
        lock.lock()
        let running = isRunning
        lock.unlock()
        guard running else { return }
        
        if isMicrophoneTranscribingAllowed {
            print("🎙️ [AudioObserver] Microphone is in use (Meeting / Audio Recording active). Starting user voice transcription.")
            startMicrophoneCapture()
        } else {
            print("💤 [AudioObserver] Microphone is idle (meeting/recording ended). Mic transcription paused.")
            // Flush any remaining user speech
            if let tail = micVADStream.flush() {
                processSpeechChunk(source: "Microphone (User)", samples: tail)
            }
            pauseMicrophoneCapture()
        }
    }
    
    // MARK: - Transcription Dispatcher
    
    private func processSpeechChunk(source: String, samples: [Float]) {
        guard !samples.isEmpty else { return }
        
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }
            
            guard let result = await self.transcriber.transcribe(audioSamples: samples) else {
                return
            }
            
            let trimmedText = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard Self.isMeaningfulSpeech(trimmedText) else { return }
            
            // Privacy redaction
            let (sanitized, wasRedacted) = self.privacy.sanitizeText(trimmedText)
            guard !sanitized.isEmpty, Self.isMeaningfulSpeech(sanitized) else { return }
            
            let langUpper = result.language.uppercased()
            let sourceLabel = "\(source) [\(langUpper)]"
            
            let icon = source.contains("Microphone") ? "🎙️" : "🔊"
            print("\(icon) [AudioObserver/Whisper] [\(langUpper)]: \"\(sanitized)\"")
            
            self.delegate?.didTranscribeSpeech(source: sourceLabel, text: sanitized, isRedacted: wasRedacted)
        }
    }
    
    /// Filters out non-speech Whisper artifacts like [BLANK_AUDIO], [silence], coughing, and non-alphanumeric tokens
    private static func isMeaningfulSpeech(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return false }
        
        let lower = trimmed.lowercased()
        let artifacts: Set<String> = [
            "[blank_audio]", "(blank_audio)",
            "[silence]", "(silence)",
            "[noise]", "(noise)",
            "[music]", "(music)",
            "[applause]", "(applause)",
            "[screaming]", "(screaming)",
            "[laughter]", "(laughter)",
            "[laughs]", "(laughs)",
            "[coughing]", "(coughing)",
            "[cheering]", "(cheering)"
        ]
        if artifacts.contains(lower) {
            return false
        }
        
        // Ensure at least one letter or digit exists
        let hasLetters = trimmed.contains { $0.isLetter || $0.isNumber }
        if !hasLetters {
            return false
        }
        
        // If wrapped in brackets without spaces (e.g. "[snort]"), reject
        if (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")) || (trimmed.hasPrefix("(") && trimmed.hasSuffix(")")) {
            if !trimmed.contains(" ") {
                return false
            }
        }
        
        return true
    }
    
    // MARK: - Microphone Capture (Local User)
    
    private func startMicrophoneCapture() {
        lock.lock()
        defer { lock.unlock() }
        
        guard isRunning, !isMicEngineActive else { return }
        
        let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        guard micStatus == .authorized else {
            if micStatus == .notDetermined {
                AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                    if granted { self?.startMicrophoneCapture() }
                }
            }
            return
        }
        
        let engine = AVAudioEngine()
        self.audioEngine = engine
        let node = engine.inputNode
        let format = node.outputFormat(forBus: 0)
        
        guard format.sampleRate > 0 && format.channelCount > 0 else {
            print("⚠️ [AudioObserver] Microphone input node format invalid: \(format)")
            return
        }
        
        node.removeTap(onBus: 0)
        node.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] (buffer, _) in
            guard let self = self else { return }
            self.lock.lock()
            let active = self.isRunning && self.isMicEngineActive
            let allowed = self.isMicrophoneTranscribingAllowed
            self.lock.unlock()
            
            guard active && allowed else { return }
            
            if let samples16k = self.micResampler.resample(buffer: buffer) {
                self.micVADStream.append(samples: samples16k)
            }
        }
        
        do {
            engine.prepare()
            try engine.start()
            isMicEngineActive = true
            print("🎙️ [AudioObserver] Microphone capture active with Whisper ANE transcription.")
        } catch {
            print("⚠️ [AudioObserver] Failed to start microphone audio engine: \(error.localizedDescription)")
        }
    }
    
    private func pauseMicrophoneCapture() {
        lock.lock()
        defer { lock.unlock() }
        
        guard isMicEngineActive, let engine = audioEngine else { return }
        isMicEngineActive = false
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        self.audioEngine = nil
    }
    
    // MARK: - System Audio Capture (YouTube / Meetings via ScreenCaptureKit)
    
    private func startSystemAudioCapture() {
        lock.lock()
        guard isRunning, !isSystemStreamActive else {
            lock.unlock()
            return
        }
        lock.unlock()
        
        Task.detached(priority: .userInitiated) { [weak self] in
            guard let self = self else { return }
            
            do {
                let shareable = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
                guard let display = shareable.displays.first else {
                    print("⚠️ [AudioObserver] No display found for ScreenCaptureKit audio.")
                    return
                }
                
                let filter = SCContentFilter(display: display, excludingWindows: [])
                let config = SCStreamConfiguration()
                config.capturesAudio = true
                config.excludesCurrentProcessAudio = true
                // Standard macOS audio hardware sample rate & channels
                config.sampleRate = 48000
                config.channelCount = 2
                // ScreenCaptureKit requires display frames to tick the audio clock
                config.width = 4
                config.height = 4
                config.minimumFrameInterval = CMTime(value: 1, timescale: 5)
                
                let sink = SystemAudioStreamSink(parent: self)
                let stream = SCStream(filter: filter, configuration: config, delegate: sink)
                try stream.addStreamOutput(sink, type: .screen, sampleHandlerQueue: self.systemAudioQueue)
                try stream.addStreamOutput(sink, type: .audio, sampleHandlerQueue: self.systemAudioQueue)
                
                try await stream.startCapture()
                
                let success = self.didStartSystemStream(stream: stream, sink: sink)
                if !success {
                    Task { try? await stream.stopCapture() }
                    return
                }
                
                print("🔊 [AudioObserver] System audio stream active (Transcribes whenever sound is played by system).")
            } catch {
                print("⚠️ [AudioObserver] Failed to initialize ScreenCaptureKit system audio: \(error.localizedDescription)")
            }
        }
    }
    
    private func didStartSystemStream(stream: SCStream, sink: SystemAudioStreamSink) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard isRunning else { return false }
        self.systemCaptureStream = stream
        self.systemStreamSink = sink
        self.isSystemStreamActive = true
        return true
    }
    
    fileprivate func appendSystemAudioBuffer(_ sampleBuffer: CMSampleBuffer) {
        lock.lock()
        let active = isRunning && isSystemStreamActive
        lock.unlock()
        guard active else { return }
        
        guard let extracted = AudioResampler.extractFloatSamplesFromCMSampleBuffer(sampleBuffer) else { return }
        let samples16k = AudioResampler.resampleTo16k(samples: extracted.samples, fromSampleRate: extracted.sampleRate)
        guard !samples16k.isEmpty else { return }
        
        // System audio is passed to VAD: when sound is played (RMS >= threshold), speech is captured and transcribed
        systemVADStream.append(samples: samples16k)
    }
    
    // MARK: - Lifecycle Control
    
    public func stop() {
        lock.lock()
        defer { lock.unlock() }
        
        guard isRunning else { return }
        isRunning = false
        
        micDetector.stop()
        pauseMicrophoneCapture()
        
        if isSystemStreamActive, let stream = systemCaptureStream {
            isSystemStreamActive = false
            Task {
                try? await stream.stopCapture()
            }
            self.systemCaptureStream = nil
            self.systemStreamSink = nil
        }
        
        // Flush any remaining active utterances
        if let micTail = micVADStream.flush() {
            processSpeechChunk(source: "Microphone (User)", samples: micTail)
        }
        if let sysTail = systemVADStream.flush() {
            processSpeechChunk(source: "System Audio (YouTube / Meet)", samples: sysTail)
        }
        
        print("🛑 [AudioObserver] Audio streams stopped.")
    }
}

// MARK: - ScreenCaptureKit Sink

private final class SystemAudioStreamSink: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    private weak var parent: AudioObserver?
    
    init(parent: AudioObserver) {
        self.parent = parent
    }
    
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .audio else { return }
        parent?.appendSystemAudioBuffer(sampleBuffer)
    }
    
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        print("⚠️ [AudioObserver] ScreenCaptureKit audio stream stopped: \(error.localizedDescription)")
    }
}
