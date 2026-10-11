import Foundation
import AppKit
import ApplicationServices
import CortexCore

public protocol ScreenObserverDelegate: AnyObject, Sendable {
    func didDetectScreenContextChange(appName: String, bundleId: String?, windowTitle: String, url: String?, focusedElement: UIElementMetadata)
}

public final class ScreenObserver: @unchecked Sendable {
    public static let shared = ScreenObserver()
    public weak var delegate: ScreenObserverDelegate?
    
    private let systemWideElement: AXUIElement
    private var isObserving = false
    private var lastKnownApp: String = ""
    private var lastKnownWindow: String = ""
    private var lastKnownURL: String = ""
    
    private init() {
        self.systemWideElement = AXUIElementCreateSystemWide()
    }
    
    public func start() {
        guard !isObserving else { return }
        isObserving = true
        
        let nc = NSWorkspace.shared.notificationCenter
        
        // Listen to application activation
        nc.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.pollActiveScreenState()
        }
        
        // Poll for window and focus shifts (every 1.5 seconds)
        Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.pollActiveScreenState()
        }
        
        print("🖥️ [ScreenObserver] Real-time on-screen context, window hierarchy, and URL observer active.")
    }
    
    public func stop() {
        isObserving = false
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }
    
    /// Queries the full on-screen state: active app, window title, document/URL, and focused UI element
    public func pollActiveScreenState() {
        let app = NSWorkspace.shared.frontmostApplication
        let appName = app?.localizedName ?? "Finder"
        let bundleId = app?.bundleIdentifier
        let pid = app?.processIdentifier ?? 0
        
        let appElement = AXUIElementCreateApplication(pid)
        
        // 1. Get Active Window Title
        var windowElementRef: CFTypeRef?
        var windowTitle = "Main Window"
        if AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowElementRef) == .success,
           let windowElement = windowElementRef {
            var titleRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(windowElement as! AXUIElement, kAXTitleAttribute as CFString, &titleRef) == .success,
               let title = titleRef as? String {
                windowTitle = title
            }
        }
        
        // 2. Extract Active URL (if browser)
        let activeURL = extractBrowserURL(appName: appName, bundleId: bundleId, appElement: appElement)
        
        // 3. Get Currently Focused UI Element
        var focusedElementRef: CFTypeRef?
        var focusedElementMeta = UIElementMetadata(role: "AXApplication", title: appName)
        
        if AXUIElementCopyAttributeValue(systemWideElement, kAXFocusedUIElementAttribute as CFString, &focusedElementRef) == .success,
           let focusedElement = focusedElementRef {
            let elem = focusedElement as! AXUIElement
            var roleRef: CFTypeRef?
            var titleRef: CFTypeRef?
            var valueRef: CFTypeRef?
            
            AXUIElementCopyAttributeValue(elem, kAXRoleAttribute as CFString, &roleRef)
            AXUIElementCopyAttributeValue(elem, kAXTitleAttribute as CFString, &titleRef)
            AXUIElementCopyAttributeValue(elem, kAXValueAttribute as CFString, &valueRef)
            
            let role = (roleRef as? String) ?? "AXFocusedElement"
            let title = (titleRef as? String)
            let value = (valueRef as? String)
            
            focusedElementMeta = UIElementMetadata(
                role: role,
                title: title,
                value: value
            )
        }
        
        // Only trigger delegate if screen context meaningfully changed
        if appName != lastKnownApp || windowTitle != lastKnownWindow || (activeURL ?? "") != lastKnownURL {
            lastKnownApp = appName
            lastKnownWindow = windowTitle
            lastKnownURL = activeURL ?? ""
            
            delegate?.didDetectScreenContextChange(
                appName: appName,
                bundleId: bundleId,
                windowTitle: windowTitle,
                url: activeURL,
                focusedElement: focusedElementMeta
            )
        }
    }
    
    private func extractBrowserURL(appName: String, bundleId: String?, appElement: AXUIElement) -> String? {
        let name = appName.lowercased()
        guard name.contains("safari") || name.contains("chrome") || name.contains("arc") || name.contains("brave") || name.contains("edge") else {
            return nil
        }
        
        // Try reading AXDocument attribute
        var windowRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &windowRef) == .success,
           let window = windowRef {
            var docRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(window as! AXUIElement, "AXDocument" as CFString, &docRef) == .success,
               let doc = docRef as? String, doc.hasPrefix("http") {
                return doc
            }
        }
        
        return nil
    }
}
