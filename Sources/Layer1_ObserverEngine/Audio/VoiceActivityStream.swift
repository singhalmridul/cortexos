import Foundation

/// Voice Activity Detection (VAD) audio stream slicer that continuously calculates
/// audio energy (RMS) to isolate speech segments from ambient silence.
public final class VoiceActivityStream: @unchecked Sendable {
    public let sourceName: String
    public let rmsThreshold: Float
    public let silenceTimeoutSamples: Int
    public let minSpeechDurationSamples: Int
    public let maxSpeechDurationSamples: Int
    
    private var speechBuffer: [Float] = []
    private var silenceSampleCount: Int = 0
    private var isSpeaking: Bool = false
    private let lock = NSLock()
    
    public var onSpeechUtteranceDetected: (([Float]) -> Void)?
    
    public init(
        sourceName: String,
        rmsThreshold: Float = 0.010,
        silenceTimeoutSeconds: Double = 1.0,
        maxDurationSeconds: Double = 8.0
    ) {
        self.sourceName = sourceName
        self.rmsThreshold = rmsThreshold
        self.silenceTimeoutSamples = Int(16000.0 * silenceTimeoutSeconds)
        self.minSpeechDurationSamples = Int(16000.0 * 0.4) // At least 400ms to ignore clicks/coughs
        self.maxSpeechDurationSamples = Int(16000.0 * maxDurationSeconds)
    }
    
    public func append(samples: [Float]) {
        guard !samples.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        
        // Calculate RMS energy of current audio buffer
        var sumSquares: Float = 0
        for s in samples {
            sumSquares += s * s
        }
        let rms = sqrt(sumSquares / Float(samples.count))
        let hasVoice = rms >= rmsThreshold
        
        if hasVoice {
            isSpeaking = true
            silenceSampleCount = 0
            speechBuffer.append(contentsOf: samples)
            
            // If continuous speech reaches the maximum window (e.g. video / podcast / meeting)
            if speechBuffer.count >= maxSpeechDurationSamples {
                let chunkToTranscribe = speechBuffer
                // Preserve a 0.5s overlap (8000 samples) so words spanning boundaries are retained
                let overlapCount = 8000
                if speechBuffer.count > overlapCount {
                    speechBuffer = Array(speechBuffer.suffix(overlapCount))
                } else {
                    speechBuffer.removeAll(keepingCapacity: true)
                }
                silenceSampleCount = 0
                lock.unlock()
                onSpeechUtteranceDetected?(chunkToTranscribe)
                lock.lock()
            }
        } else {
            if isSpeaking {
                silenceSampleCount += samples.count
                speechBuffer.append(contentsOf: samples) // preserve natural pause
                
                if silenceSampleCount >= silenceTimeoutSamples {
                    let totalSamples = speechBuffer
                    let minSamples = minSpeechDurationSamples
                    
                    speechBuffer.removeAll(keepingCapacity: true)
                    silenceSampleCount = 0
                    isSpeaking = false
                    
                    if totalSamples.count >= minSamples {
                        lock.unlock()
                        onSpeechUtteranceDetected?(totalSamples)
                        lock.lock()
                    }
                }
            }
        }
    }
    
    public func flush() -> [Float]? {
        lock.lock()
        defer { lock.unlock() }
        guard isSpeaking, speechBuffer.count >= minSpeechDurationSamples else {
            speechBuffer.removeAll(keepingCapacity: true)
            isSpeaking = false
            silenceSampleCount = 0
            return nil
        }
        let chunk = speechBuffer
        speechBuffer.removeAll(keepingCapacity: true)
        isSpeaking = false
        silenceSampleCount = 0
        return chunk
    }
}
