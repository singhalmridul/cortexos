import Foundation
import ApplicationServices

public struct PermissionManager {
    /// Checks if Accessibility privileges are currently granted
    public static func isAccessibilityGranted() -> Bool {
        return AXIsProcessTrusted()
    }
    
    /// Prompts the macOS system prompt to grant Accessibility permissions if not already trusted
    @discardableResult
    public static func requestAccessibility(promptIfNeeded: Bool = true) -> Bool {
        if isAccessibilityGranted() {
            return true
        }
        
        if promptIfNeeded {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            return AXIsProcessTrustedWithOptions(options)
        }
        
        return false
    }
}
