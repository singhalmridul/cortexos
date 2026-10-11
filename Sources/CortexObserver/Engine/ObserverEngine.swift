import Foundation
import CoreGraphics
import AppKit
import CortexCore

public final class ObserverEngine: @unchecked Sendable,
    EventTapDelegate,
    AccessoryObserverDelegate,
    ScreenObserverDelegate,
    ClipboardObserverDelegate,
    SystemPresenceDelegate,
    DownloadsObserverDelegate,
    AudioObserverDelegate {
    
    public static let shared = ObserverEngine()
    
    private let eventTap = EventTapService()
    private let accessibility = AccessibilityInspector.shared
    private let privacy = PrivacyFilter.shared
    private let debouncer = SemanticDebouncer()
    private let vaultWriter: MarkdownVaultWriter
    private let gitSync = GitSyncEngine.shared
    private let accessoryObserver = AccessoryObserver.shared
    private let screenObserver = ScreenObserver.shared
    private let clipboardObserver = ClipboardObserver.shared
    private let visualFrameObserver = VisualFrameObserver.shared
    private let systemPresence = SystemPresenceObserver.shared
    private let downloadsObserver = DownloadsObserver.shared
    private let audioObserver = AudioObserver.shared
    
    private var isRunning: Bool = false
    
    public init(customVaultPath: String? = nil) {
        self.vaultWriter = MarkdownVaultWriter(vaultPath: customVaultPath)
        self.eventTap.delegate = self
        self.accessoryObserver.delegate = self
        self.screenObserver.delegate = self
        self.clipboardObserver.delegate = self
        self.systemPresence.delegate = self
        self.downloadsObserver.delegate = self
        self.audioObserver.delegate = self
        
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
            
            // Start peripheral, clipboard, presence, downloads, audio & on-screen observers
            accessoryObserver.start()
            screenObserver.start()
            clipboardObserver.start()
            systemPresence.start()
            downloadsObserver.start()
            audioObserver.start()
            
            // Capture initial screen state across displays
            _ = visualFrameObserver.captureVisualState(vaultURL: vaultWriter.vaultURL, force: true)
            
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
        accessoryObserver.stop()
        screenObserver.stop()
        clipboardObserver.stop()
        systemPresence.stop()
        downloadsObserver.stop()
        audioObserver.stop()
        gitSync.stopAutoSync()
        isRunning = false
        print("🛑 [CortexObserver] Engine stopped.")
    }
    
    // MARK: - Current App & Window Context
    
    private func currentAppContext() -> (name: String, bundleId: String?, windowTitle: String) {
        let app = NSWorkspace.shared.frontmostApplication
        let name = app?.localizedName ?? "System"
        let bundleId = app?.bundleIdentifier
        let windowTitle = "Active Window"
        return (name, bundleId, windowTitle)
    }
    
    // MARK: - EventTapDelegate (Keystrokes & Clicks/Gestures)
    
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
        
        let eventType: EventType
        switch type {
        case .rightMouseDown:
            eventType = .mouseRightClick
        case .otherMouseDown:
            eventType = .mouseMiddleClick
        case .leftMouseDragged:
            eventType = .mouseDrag
        default:
            eventType = .mouseClick
        }
        
        // Capture visual screen frame for key actions
        let visualPath = visualFrameObserver.captureVisualState(vaultURL: vaultWriter.vaultURL)
        
        let action = ObservedAction(
            eventType: eventType,
            appName: appName,
            windowTitle: windowTitle,
            element: element,
            payload: nil,
            visualAssetPath: visualPath,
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
    
    // MARK: - AudioObserverDelegate (Microphone & Speaker Speech Transcription)
    
    public func didTranscribeSpeech(source: String, text: String, isRedacted: Bool) {
        let (appName, _, windowTitle) = currentAppContext()
        let visualPath = visualFrameObserver.captureVisualState(vaultURL: vaultWriter.vaultURL)
        
        let action = ObservedAction(
            eventType: .audioTranscribed,
            appName: appName,
            windowTitle: windowTitle,
            element: UIElementMetadata(role: "AudioSpeech", title: source),
            payload: "Spoken Speech: \"\(text)\"",
            visualAssetPath: visualPath,
            isRedacted: isRedacted
        )
        handleCommittedAction(action)
    }
    
    // MARK: - ClipboardObserverDelegate (Copy / Paste Data Transfer)
    
    public func didDetectClipboardCopy(content: String, isRedacted: Bool) {
        let (appName, _, windowTitle) = currentAppContext()
        let visualPath = visualFrameObserver.captureVisualState(vaultURL: vaultWriter.vaultURL)
        
        let action = ObservedAction(
            eventType: .clipboardCopy,
            appName: appName,
            windowTitle: windowTitle,
            element: UIElementMetadata(role: "Clipboard", title: "NSPasteboard"),
            payload: "Copied: \"\(content)\"",
            visualAssetPath: visualPath,
            isRedacted: isRedacted
        )
        handleCommittedAction(action)
    }
    
    // MARK: - SystemPresenceDelegate (Sleep, Wake, Screen Lock/Unlock)
    
    public func didDetectPresenceChange(event: String, details: String) {
        let action = ObservedAction(
            eventType: .systemPresence,
            appName: "macOS System",
            windowTitle: event,
            element: UIElementMetadata(role: "Presence", title: event),
            payload: details,
            visualAssetPath: nil,
            isRedacted: false
        )
        handleCommittedAction(action)
    }
    
    // MARK: - DownloadsObserverDelegate (File Drop & Download Activity)
    
    public func didDetectFileDownload(fileName: String, path: String) {
        let visualPath = visualFrameObserver.captureVisualState(vaultURL: vaultWriter.vaultURL)
        let action = ObservedAction(
            eventType: .fileDownloaded,
            appName: "Finder",
            windowTitle: "Downloads",
            element: UIElementMetadata(role: "DownloadedFile", title: fileName),
            payload: "File saved: \(fileName)",
            visualAssetPath: visualPath,
            isRedacted: false
        )
        handleCommittedAction(action)
    }
    
    // MARK: - AccessoryObserverDelegate (Hardware, Audio I/O, Displays)
    
    public func didDetectAccessoryChange(event: String, details: String) {
        let action = ObservedAction(
            eventType: .accessoryChanged,
            appName: "Hardware / System",
            windowTitle: event,
            element: UIElementMetadata(role: "HardwareAccessory", title: event),
            payload: details,
            visualAssetPath: nil,
            isRedacted: false
        )
        handleCommittedAction(action)
    }
    
    // MARK: - ScreenObserverDelegate (On-Screen Active Windows, URLs & Focus)
    
    public func didDetectScreenContextChange(appName: String, bundleId: String?, windowTitle: String, url: String?, focusedElement: UIElementMetadata) {
        if privacy.isAppBlacklisted(bundleId: bundleId, appName: appName) { return }
        
        let visualPath = visualFrameObserver.captureVisualState(vaultURL: vaultWriter.vaultURL, force: true)
        let payload = url != nil ? "URL: \(url!)" : "Window Title: \(windowTitle)"
        
        let action = ObservedAction(
            eventType: .screenContext,
            appName: appName,
            windowTitle: windowTitle,
            element: focusedElement,
            payload: payload,
            visualAssetPath: visualPath,
            isRedacted: false
        )
        handleCommittedAction(action)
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
        if let visual = action.visualAssetPath {
            detail += " [📸 \(visual)]"
        }
        print("[\(timeStr)] [\(action.appName)] \(action.eventType.rawValue.uppercased()) | \(detail)")
    }
}
