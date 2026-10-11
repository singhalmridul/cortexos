import Foundation
import CoreGraphics
import AppKit
import CortexCore

public final class ObserverEngine: @unchecked Sendable, EventTapDelegate {
    public static let shared = ObserverEngine()
    
    private let eventTap = EventTapService()
    private let accessibility = AccessibilityInspector.shared
    private let privacy = PrivacyFilter.shared
    private let debouncer = SemanticDebouncer()
    private let vaultWriter: MarkdownVaultWriter
    private let gitSync = GitSyncEngine.shared
    
    private var isRunning: Bool = false
    
    public init(customVaultPath: String? = nil) {
        self.vaultWriter = MarkdownVaultWriter(vaultPath: customVaultPath)
        self.eventTap.delegate = self
        
        // Listen to flushed debounced actions (e.g. typing bursts, scroll bursts)
        self.debouncer.onActionCommitted = { [weak self] action in
            self?.handleCommittedAction(action)
        }
    }
    
    public func start() -> Bool {
        guard !isRunning else { return true }
        
        let success = eventTap.start()
        if success {
            isRunning = true
            print("🧠 [CortexObserver] Engine active. Vault: \(vaultWriter.vaultURL.path)")
            
            // Start background Git sync if configured
            let config = CortexConfig.load()
            if config.isTokenConfigured {
                print("☁️ [CortexObserver] GitHub Auto-Sync enabled for repo: \(config.repoOwner)/\(config.repoName)")
                gitSync.startAutoSync()
                Task {
                    await gitSync.syncNow()
                }
            } else {
                print("ℹ️ [CortexObserver] GitHub Sync not configured. Add token to .cortex_config.json to activate.")
            }
        } else {
            print("⚠️ [CortexObserver] Failed to create event tap. Check Accessibility permissions.")
        }
        return success
    }
    
    public func stop() {
        guard isRunning else { return }
        debouncer.flushTypingBuffer()
        debouncer.flushScrollBuffer()
        eventTap.stop()
        gitSync.stopAutoSync()
        isRunning = false
        print("🛑 [CortexObserver] Engine stopped.")
    }
    
    // MARK: - Current App & Window Context
    
    private func currentAppContext() -> (name: String, bundleId: String?, windowTitle: String) {
        let app = NSWorkspace.shared.frontmostApplication
        let name = app?.localizedName ?? "System"
        let bundleId = app?.bundleIdentifier
        
        // Window title can be queried from accessibility
        let windowTitle = "Active Window"
        return (name, bundleId, windowTitle)
    }
    
    // MARK: - EventTapDelegate
    
    public func didCaptureMouseEvent(type: CGEventType, location: CGPoint) {
        let (appName, bundleId, windowTitle) = currentAppContext()
        
        // 1. Check blacklist
        if privacy.isAppBlacklisted(bundleId: bundleId, appName: appName) {
            return
        }
        
        // 2. Clicking outside flushes any active typing buffer
        debouncer.flushTypingBuffer()
        
        // 3. Inspect UI Element under cursor
        let element = accessibility.elementAt(point: location)
        
        let eventType: EventType = (type == .rightMouseDown) ? .mouseRightClick : .mouseClick
        
        let action = ObservedAction(
            eventType: eventType,
            appName: appName,
            windowTitle: windowTitle,
            element: element,
            payload: nil,
            isRedacted: false
        )
        
        handleCommittedAction(action)
    }
    
    public func didCaptureScrollEvent(deltaY: Int, location: CGPoint) {
        let (appName, bundleId, windowTitle) = currentAppContext()
        if privacy.isAppBlacklisted(bundleId: bundleId, appName: appName) { return }
        
        let element = accessibility.elementAt(point: location)
        debouncer.handleScroll(
            deltaY: deltaY,
            element: element,
            appName: appName,
            windowTitle: windowTitle
        )
    }
    
    public func didCaptureKeyEvent(characters: String, keyCode: Int64, location: CGPoint) {
        let (appName, bundleId, windowTitle) = currentAppContext()
        if privacy.isAppBlacklisted(bundleId: bundleId, appName: appName) { return }
        
        let element = accessibility.elementAt(point: location)
        
        // Secure password field protection
        if privacy.isSecureInput(element: element) {
            return
        }
        
        debouncer.handleKeyPress(
            character: characters,
            keyCode: keyCode,
            element: element,
            appName: appName,
            windowTitle: windowTitle
        )
    }
    
    private func handleCommittedAction(_ action: ObservedAction) {
        vaultWriter.appendAction(action)
        
        // Terminal feedback
        let timeStr = DateFormatter.localizedString(from: action.timestamp, dateStyle: .none, timeStyle: .medium)
        var detail = action.element.role
        if let title = action.element.title, !title.isEmpty {
            detail += " \"\(title)\""
        }
        if let payload = action.payload {
            detail += " -> \(payload)"
        }
        print("[\(timeStr)] [\(action.appName)] \(action.eventType.rawValue.uppercased()) | \(detail)")
    }
}
