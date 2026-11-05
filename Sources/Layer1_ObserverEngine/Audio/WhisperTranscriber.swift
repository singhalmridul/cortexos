import Foundation
import WhisperKit

/// Dedicated actor executing on-device OpenAI Whisper speech-to-text inference
/// accelerated via Apple Neural Engine (ANE) and Metal GPU.
public actor WhisperTranscriber {
    private var whisperKit: WhisperKit?
    private var isInitializing = false
    public let modelName: String
    public let configuredLanguage: String?
    
    public init(modelName: String = "openai_whisper-base", language: String? = nil) {
        self.modelName = modelName
        self.configuredLanguage = language
    }
    
    /// Pre-warms or loads the CoreML Whisper model into Apple Neural Engine memory.
    public func initializeIfNeeded() async {
        guard whisperKit == nil, !isInitializing else { return }
        isInitializing = true
        defer { isInitializing = false }
        
        print("🧠 [WhisperKit] Initializing Neural Engine speech model '\(modelName)'...")
        print("⚡ [WhisperKit] Supports 99+ languages with automatic language detection.")
        do {
            let config = WhisperKitConfig(
                model: modelName,
                verbose: false,
                logLevel: .none
            )
            let kit = try await WhisperKit(config)
            self.whisperKit = kit
            print("✓ [WhisperKit] Speech model ready on Apple Neural Engine / GPU.")
        } catch {
            print("⚠️ [WhisperKit] Failed to initialize model '\(modelName)': \(error.localizedDescription)")
            print("   Attempting fallback to 'openai_whisper-tiny'...")
            do {
                let fallbackConfig = WhisperKitConfig(
                    model: "openai_whisper-tiny",
                    verbose: false,
                    logLevel: .none
                )
                let kit = try await WhisperKit(fallbackConfig)
                self.whisperKit = kit
                print("✓ [WhisperKit] Fallback tiny model loaded successfully.")
            } catch {
                print("❌ [WhisperKit] Could not initialize fallback model: \(error.localizedDescription)")
            }
        }
    }
    
    /// Transcribes an array of 16kHz Float32 mono PCM samples into text with language detection.
    public func transcribe(audioSamples: [Float]) async -> (text: String, language: String)? {
        if whisperKit == nil {
            await initializeIfNeeded()
        }
        guard let kit = whisperKit else { return nil }
        
        var decodeOptions = DecodingOptions(task: .transcribe)
        if let lang = configuredLanguage, lang != "auto", !lang.isEmpty {
            decodeOptions.language = lang
        }
        decodeOptions.wordTimestamps = false
        decodeOptions.temperature = 0.0 // Greedy sampling for maximum accuracy
        
        do {
            let results: [TranscriptionResult] = try await kit.transcribe(
                audioArray: audioSamples,
                decodeOptions: decodeOptions
            )
            
            let combinedText = results
                .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            
            guard !combinedText.isEmpty else { return nil }
            
            let detectedLanguage = results.first?.language ?? "auto"
            return (text: combinedText, language: detectedLanguage)
        } catch {
            return nil
        }
    }
}
