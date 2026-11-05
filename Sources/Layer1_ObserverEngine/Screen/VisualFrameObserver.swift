import Foundation
import ScreenCaptureKit
import Vision
import AppKit

public struct VisualCaptureResult: Sendable {
    public let assetPath: String
    public let extractedText: String
}

public final class VisualFrameObserver: @unchecked Sendable {
    public static let shared = VisualFrameObserver()
    
    private let lock = NSLock()
    private var lastCaptureTime: Date = Date.distantPast
    private let minCaptureInterval: TimeInterval = 3.0
    
    private let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()
    
    public var onTextExtracted: (@Sendable (_ text: String, _ assetPath: String) -> Void)?
    
    private init() {}
    
    /// Captures snapshots across displays and extracts on-screen visible text using Apple Vision OCR
    public func captureVisualState(vaultURL: URL, force: Bool = false) -> String? {
        lock.lock()
        defer { lock.unlock() }
        
        let now = Date()
        if !force && now.timeIntervalSince(lastCaptureTime) < minCaptureInterval {
            return nil
        }
        lastCaptureTime = now
        
        let dayString = dateFormatter.string(from: now)
        let assetsDir = vaultURL.appendingPathComponent("assets/\(dayString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
        
        let timestamp = Int(now.timeIntervalSince1970)
        let expectedPath = "assets/\(dayString)/frame_\(timestamp)_disp0.jpg"
        
        // Run frame capture and Apple Vision OCR on background thread
        Task.detached(priority: .utility) { [weak self] in
            do {
                let shareable = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                for (index, display) in shareable.displays.enumerated() {
                    let config = SCStreamConfiguration()
                    config.width = 1280
                    config.height = Int(1280.0 * Double(display.height) / Double(display.width))
                    config.showsCursor = true
                    
                    let filter = SCContentFilter(display: display, excludingWindows: [])
                    let cgImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                    
                    let filename = "frame_\(timestamp)_disp\(index).jpg"
                    let fileURL = assetsDir.appendingPathComponent(filename)
                    
                    // Save downscaled JPEG image
                    let bitmapRep = NSBitmapImageRep(cgImage: cgImage)
                    if let jpegData = bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.6]) {
                        try? jpegData.write(to: fileURL)
                    }
                    
                    // Run Apple Vision OCR on the display frame
                    let ocrText = self?.performVisionOCR(on: cgImage) ?? ""
                    if !ocrText.isEmpty {
                        self?.onTextExtracted?(ocrText, "assets/\(dayString)/\(filename)")
                    }
                }
            } catch {
                // Non-fatal fallback
            }
        }
        
        return expectedPath
    }
    
    /// Runs Apple Vision on-device OCR on the captured screen image
    private func performVisionOCR(on cgImage: CGImage) -> String {
        var recognizedText = ""
        let request = VNRecognizeTextRequest { request, error in
            guard error == nil,
                  let observations = request.results as? [VNRecognizedTextObservation] else {
                return
            }
            
            // Extract top OCR candidate strings
            let strings = observations.compactMap { observation in
                observation.topCandidates(1).first?.string
            }
            recognizedText = strings.joined(separator: "\n")
        }
        
        // Fast, accurate recognition using Apple Silicon Neural Engine
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try? handler.perform([request])
        
        return recognizedText
    }
}
