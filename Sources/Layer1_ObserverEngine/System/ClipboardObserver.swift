import Foundation
import AppKit
import CortexCore

public protocol ClipboardObserverDelegate: AnyObject, Sendable {
    func didDetectClipboardCopy(content: String, isRedacted: Bool)
}

public final class ClipboardObserver: @unchecked Sendable {
    public static let shared = ClipboardObserver()
    public weak var delegate: ClipboardObserverDelegate?
    
    private let pasteboard = NSPasteboard.general
    private var lastChangeCount: Int
    private var timer: Timer?
    private let privacy = PrivacyFilter.shared
    
    private init() {
        self.lastChangeCount = pasteboard.changeCount
    }
    
    public func start() {
        guard timer == nil else { return }
        lastChangeCount = pasteboard.changeCount
        
        // Poll pasteboard changeCount every 500ms (standard macOS pasteboard monitoring pattern)
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.checkForNewClipboardContent()
        }
        
        print("📋 [ClipboardObserver] Real-time copy/paste data transfer observer active.")
    }
    
    public func stop() {
        timer?.invalidate()
        timer = nil
    }
    
    private func checkForNewClipboardContent() {
        let currentCount = pasteboard.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount
        
        // Check if pasteboard has transient or concealed types (password managers use these)
        let types = pasteboard.types ?? []
        for type in types {
            let identifier = type.rawValue.lowercased()
            if identifier.contains("concealed") || identifier.contains("transient") || identifier.contains("password") {
                // Password manager clipboard - suppress!
                return
            }
        }
        
        // Extract string content
        guard let stringContent = pasteboard.string(forType: .string),
              !stringContent.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        
        // Sanitize sensitive tokens / PII
        let (sanitized, wasRedacted) = privacy.sanitizeText(stringContent)
        
        delegate?.didDetectClipboardCopy(content: sanitized, isRedacted: wasRedacted)
    }
}
