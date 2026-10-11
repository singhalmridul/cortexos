import Foundation
import CoreGraphics
import AppKit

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
    
    private init() {}
    
    /// Captures snapshots across ALL active displays (multi-monitor aware)
    public func captureVisualState(vaultURL: URL, force: Bool = false) -> String? {
        lock.lock()
        defer { lock.unlock() }
        
        let now = Date()
        if !force && now.timeIntervalSince(lastCaptureTime) < minCaptureInterval {
            return nil
        }
        
        // 1. Get all active displays
        var displayCount: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &displayCount)
        guard displayCount > 0 else { return nil }
        
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        CGGetActiveDisplayList(displayCount, &displays, &displayCount)
        
        lastCaptureTime = now
        let dayString = dateFormatter.string(from: now)
        let assetsDir = vaultURL.appendingPathComponent("assets/\(dayString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
        
        let timestamp = Int(now.timeIntervalSince1970)
        var capturedPaths: [String] = []
        
        // 2. Capture each display
        for (index, displayID) in displays.enumerated() {
            guard let displayImage = CGDisplayCreateImage(displayID) else { continue }
            
            let filename = "frame_\(timestamp)_disp\(index).jpg"
            let fileURL = assetsDir.appendingPathComponent(filename)
            
            // Downscale to max width 1280
            let originalWidth = displayImage.width
            let originalHeight = displayImage.height
            let targetWidth = min(originalWidth, 1280)
            let targetHeight = Int(Double(originalHeight) * (Double(targetWidth) / Double(originalWidth)))
            
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            guard let context = CGContext(
                data: nil,
                width: targetWidth,
                height: targetHeight,
                bitsPerComponent: 8,
                bytesPerRow: targetWidth * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { continue }
            
            context.interpolationQuality = .medium
            context.draw(displayImage, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
            
            guard let resizedImage = context.makeImage() else { continue }
            let bitmapRep = NSBitmapImageRep(cgImage: resizedImage)
            guard let jpegData = bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.6]) else { continue }
            
            try? jpegData.write(to: fileURL)
            capturedPaths.append("assets/\(dayString)/\(filename)")
        }
        
        return capturedPaths.joined(separator: ", ")
    }
}
