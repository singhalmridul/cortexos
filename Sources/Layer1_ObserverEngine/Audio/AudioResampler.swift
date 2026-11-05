import Foundation
import AVFoundation
import CoreMedia

/// High-performance audio resampler that converts arbitrary audio streams
/// (e.g., 44.1kHz/48kHz stereo/mono) into standard 16,000 Hz Float32 mono PCM for Whisper.
public final class AudioResampler: @unchecked Sendable {
    public let targetFormat: AVAudioFormat
    private var converter: AVAudioConverter?
    private let lock = NSLock()
    
    public init(targetFormat: AVAudioFormat) {
        self.targetFormat = targetFormat
    }
    
    /// Resamples an `AVAudioPCMBuffer` into an array of Float samples matching `targetFormat`.
    public func resample(buffer: AVAudioPCMBuffer) -> [Float]? {
        lock.lock()
        defer { lock.unlock() }
        
        let srcFormat = buffer.format
        if srcFormat.sampleRate == targetFormat.sampleRate && srcFormat.channelCount == targetFormat.channelCount {
            return bufferToFloats(buffer)
        }
        
        if converter == nil || converter?.inputFormat != srcFormat {
            converter = AVAudioConverter(from: srcFormat, to: targetFormat)
        }
        guard let conv = converter else { return nil }
        
        let ratio = targetFormat.sampleRate / srcFormat.sampleRate
        let targetFrameCapacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio + 100)
        guard let dstPCM = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: targetFrameCapacity) else { return nil }
        
        var error: NSError?
        var inputGiven = false
        let status = conv.convert(to: dstPCM, error: &error) { _, outStatus in
            if !inputGiven {
                inputGiven = true
                outStatus.pointee = .haveData
                return buffer
            } else {
                outStatus.pointee = .noDataNow
                return nil
            }
        }
        
        if (status == .haveData || status == .inputRanDry) && dstPCM.frameLength > 0 {
            return bufferToFloats(dstPCM)
        }
        return nil
    }
    
    private func bufferToFloats(_ buffer: AVAudioPCMBuffer) -> [Float] {
        guard let channelData = buffer.floatChannelData else { return [] }
        let count = Int(buffer.frameLength)
        let ptr = channelData[0]
        return Array(UnsafeBufferPointer(start: ptr, count: count))
    }
    
    /// Safely extracts Float PCM samples from a ScreenCaptureKit `CMSampleBuffer`, downmixing multi-channel audio to mono.
    public static func extractFloatSamplesFromCMSampleBuffer(_ sampleBuffer: CMSampleBuffer) -> (samples: [Float], sampleRate: Double)? {
        guard let desc = CMSampleBufferGetFormatDescription(sampleBuffer) else { return nil }
        guard let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(desc)?.pointee else { return nil }
        
        let numSamples = CMSampleBufferGetNumSamples(sampleBuffer)
        guard numSamples > 0 else { return nil }
        
        let channelCount = Int(asbd.mChannelsPerFrame)
        let sampleRate = asbd.mSampleRate
        
        // Allocate temporary buffer list to extract memory block
        let bufferListSize = MemoryLayout<AudioBufferList>.size + (channelCount - 1) * MemoryLayout<AudioBuffer>.size
        let ablData = UnsafeMutableRawPointer.allocate(byteCount: bufferListSize, alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { ablData.deallocate() }
        let ablPtr = ablData.bindMemory(to: AudioBufferList.self, capacity: 1)
        
        var blockBuffer: CMBlockBuffer?
        let status = CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(
            sampleBuffer,
            bufferListSizeNeededOut: nil,
            bufferListOut: ablPtr,
            bufferListSize: bufferListSize,
            blockBufferAllocator: nil,
            blockBufferMemoryAllocator: nil,
            flags: 0,
            blockBufferOut: &blockBuffer
        )
        guard status == noErr, let _ = blockBuffer else { return nil }
        
        let buffers = UnsafeMutableAudioBufferListPointer(ablPtr)
        var resultFloats: [Float] = []
        resultFloats.reserveCapacity(numSamples)
        
        if asbd.mFormatFlags & kAudioFormatFlagIsNonInterleaved != 0 {
            // Non-interleaved: each channel has its own buffer pointer
            guard buffers.count >= 1, let channel0 = buffers[0].mData?.bindMemory(to: Float.self, capacity: numSamples) else {
                return nil
            }
            if channelCount == 1 {
                resultFloats.append(contentsOf: UnsafeBufferPointer(start: channel0, count: numSamples))
            } else if channelCount >= 2, let channel1 = buffers[1].mData?.bindMemory(to: Float.self, capacity: numSamples) {
                // Downmix stereo to mono
                for i in 0..<numSamples {
                    resultFloats.append((channel0[i] + channel1[i]) * 0.5)
                }
            }
        } else {
            // Interleaved: single buffer with [L, R, L, R, ...]
            guard buffers.count >= 1, let interleaved = buffers[0].mData?.bindMemory(to: Float.self, capacity: numSamples * channelCount) else {
                return nil
            }
            if channelCount == 1 {
                resultFloats.append(contentsOf: UnsafeBufferPointer(start: interleaved, count: numSamples))
            } else {
                // Downmix interleaved channels to mono
                for i in 0..<numSamples {
                    var sum: Float = 0
                    for ch in 0..<channelCount {
                        sum += interleaved[i * channelCount + ch]
                    }
                    resultFloats.append(sum / Float(channelCount))
                }
            }
        }
        
        return (samples: resultFloats, sampleRate: sampleRate)
    }
    
    /// Resamples arbitrary sample-rate Float samples (e.g. 48kHz or 44.1kHz) to standard 16,000 Hz.
    public static func resampleTo16k(samples: [Float], fromSampleRate: Double) -> [Float] {
        guard fromSampleRate != 16000.0, !samples.isEmpty else { return samples }
        let ratio = fromSampleRate / 16000.0
        let newCount = Int(Double(samples.count) / ratio)
        guard newCount > 0 else { return [] }
        
        var output = [Float](repeating: 0, count: newCount)
        for i in 0..<newCount {
            let srcIndex = Double(i) * ratio
            let idxFloor = Int(srcIndex)
            let frac = Float(srcIndex - Double(idxFloor))
            
            if idxFloor + 1 < samples.count {
                output[i] = samples[idxFloor] * (1.0 - frac) + samples[idxFloor + 1] * frac
            } else if idxFloor < samples.count {
                output[i] = samples[idxFloor]
            }
        }
        return output
    }
}
