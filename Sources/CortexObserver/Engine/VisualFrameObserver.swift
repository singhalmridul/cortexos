import Foundation
import ScreenCaptureKit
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
    
    /// Captures snapshots across all active displays asynchronously without blocking the main thread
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
        
        // Run capture asynchronously on background QoS thread
        Task.detached(priority: .utility) {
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
                    
                    let bitmapRep = NSBitmapImageRep(cgImage: cgImage)
                    if let jpegData = bitmapRep.representation(using: .jpeg, properties: [.compressionFactor: 0.6]) {
                        try? jpegData.write(to: fileURL)
                    }
                }
            } catch {
                // Non-fatal: if display capture is temporarily locked, ignore silently
            }
        }
        
        return expectedPath
    }
}
