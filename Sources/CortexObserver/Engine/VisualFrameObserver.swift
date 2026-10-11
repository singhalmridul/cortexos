import Foundation
import CoreGraphics
import AppKit

public final class VisualFrameObserver: @unchecked Sendable {
    public static let shared = VisualFrameObserver()
    
    private let lock = NSLock()
    private var lastCaptureTime: Date = Date.distantPast
    private let minCaptureInterval: TimeInterval = 3.0 // Limit to at most 1 frame per 3s
    
    private let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()
    
    private init() {}
    
    /// Captures a lightweight, downscaled snapshot of what is currently visible on the user's screen
    public func captureVisualState(vaultURL: URL, force: Bool = false) -> String? {
        lock.lock()
        defer { lock.unlock() }
        
        let now = Date()
        if !force && now.timeIntervalSince(lastCaptureTime) < minCaptureInterval {
            return nil
        }
        
        guard let mainDisplayImage = CGDisplayCreateImage(CGMainDisplayID()) else {
            return nil
        }
        
        lastCaptureTime = now
        
        // Prepare assets folder: vault/assets/YYYY-MM-DD/
        let dayString = dateFormatter.string(from: now)
        let assetsDir = vaultURL.appendingPathComponent("assets/\(dayString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: assetsDir, withIntermediateDirectories: true)
        
        let timestamp = Int(now.timeIntervalSince1970)
        let filename = "frame_\(timestamp).jpg"
        let fileURL = assetsDir.appendingPathComponent(filename)
        
        // Downscale image to max width 1280 for compact storage (~40KB)
        let originalWidth = mainDisplayImage.width
        let originalHeight = mainDisplayImage.height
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
        ) else {
            return nil
        }
        
        context.interpolationQuality = .medium
        context.draw(mainDisplayImage, in: CGRect(x: 0, y: 0, width: targetWidth, height: targetHeight))
        
        guard let resizedImage = context.makeImage() else {
            return nil
        }
        
        let bitmapRep = NSBitmapImageRep(cgImage: resizedImage)
        guard let jpegData = bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.6]) else {
            return nil
        }
        
        try? jpegData.write(to: fileURL)
        
        // Return relative path for clean Markdown embedding
        return "assets/\(dayString)/\(filename)"
    }
}
