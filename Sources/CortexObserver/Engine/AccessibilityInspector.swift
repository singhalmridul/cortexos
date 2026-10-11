import Foundation
import ApplicationServices
import CoreGraphics
import CortexCore

public final class AccessibilityInspector: @unchecked Sendable {
    public static let shared = AccessibilityInspector()
    private let systemWideElement: AXUIElement
    
    private init() {
        self.systemWideElement = AXUIElementCreateSystemWide()
    }
    
    /// Queries the UI element currently positioned at screen coordinates (x, y)
    public func elementAt(point: CGPoint) -> UIElementMetadata {
        var rawElement: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(
            systemWideElement,
            Float(point.x),
            Float(point.y),
            &rawElement
        )
        
        guard result == .success, let element = rawElement else {
            return UIElementMetadata(coordinates: point)
        }
        
        let role = copyStringAttribute(element, attribute: kAXRoleAttribute) ?? "AXUnknown"
        let subrole = copyStringAttribute(element, attribute: kAXSubroleAttribute)
        let title = copyStringAttribute(element, attribute: kAXTitleAttribute)
        let description = copyStringAttribute(element, attribute: kAXDescriptionAttribute)
        let identifier = copyStringAttribute(element, attribute: kAXIdentifierAttribute)
        
        // Value might be string, number, or obscured
        let value = copyStringAttribute(element, attribute: kAXValueAttribute)
        
        // Check if input is secure
        let isSecure = checkIsSecure(element)
        
        return UIElementMetadata(
            role: role,
            subrole: subrole,
            title: title ?? description,
            value: isSecure ? "[HIDDEN_SECURE_VALUE]" : value,
            identifier: identifier,
            coordinates: point,
            isSecure: isSecure
        )
    }
    
    private func copyStringAttribute(_ element: AXUIElement, attribute: String) -> String? {
        var value: CFTypeRef?
        let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
        guard error == .success, let val = value else { return nil }
        
        if CFGetTypeID(val) == CFStringGetTypeID() {
            return val as? String
        } else if CFGetTypeID(val) == CFNumberGetTypeID() {
            return "\(val)"
        }
        return nil
    }
    
    private func checkIsSecure(_ element: AXUIElement) -> Bool {
        // 1. Check kAXIsSecureTextInputAttribute
        var secureValue: CFTypeRef?
        if AXUIElementCopyAttributeValue(
            element,
            "AXIsSecureTextInput" as CFString,
            &secureValue
        ) == .success, let sec = secureValue as? Bool {
            if sec { return true }
        }
        
        // 2. Check subrole or role containing 'secure'
        if let subrole = copyStringAttribute(element, attribute: kAXSubroleAttribute),
           subrole.lowercased().contains("secure") {
            return true
        }
        
        return false
    }
}
