import Foundation
import CoreGraphics
import AppKit
import CortexCore
import Layer2_DataEngine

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
    private let dataEngine = DataEngine.shared
    private let accessoryObserver = AccessoryObserver.shared
    private let screenObserver = ScreenObserver.shared
    private let clipboardObserver = ClipboardObserver.shared
    private let visualFrameObserver = VisualFrameObserver.shared
    private let systemPresence = SystemPresenceObserver.shared
    private let downloadsObserver = DownloadsObserver.shared
    private let audioObserver = AudioObserver.shared
    
    private var isRunning: Bool = false
    private var screenOCRTimer: Timer?
    private var lastExtractedOCRText: String = ""
    
    // Cognitive Behavioral Telemetry
    private var lastUserActionTime: Date = Date()
    private var recentClicks: [(time: Date, point: CGPoint)] = []
    private var recentContextSwitches: [Date] = []
    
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
            if action.eventType == .mouseScroll, let self = self {
                // When reading & scrolling settles, capture the new document viewport immediately
                _ = self.visualFrameObserver.captureVisualState(vaultURL: self.vaultWriter.vaultURL)
            }
            self?.handleCommittedAction(action)
        }
        
        // Listen to extracted on-screen text from Apple Vision OCR
        self.visualFrameObserver.onTextExtracted = { [weak self] ocrText, assetPath in
            self?.handleExtractedScreenText(ocrText, assetPath: assetPath)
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
            
            // Schedule periodic visual sampling (every 10s) to observe on-screen reading / visual changes
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.screenOCRTimer = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
                    guard let self = self, self.isRunning else { return }
                    _ = self.visualFrameObserver.captureVisualState(vaultURL: self.vaultWriter.vaultURL)
                }
            }
            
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
        screenOCRTimer?.invalidate()
        screenOCRTimer = nil
        gitSync.stopAutoSync()
        dataEngine.flushPendingBatch()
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
        
        let now = Date()
        let dwell = now.timeIntervalSince(lastUserActionTime)
        lastUserActionTime = now
        
        // Detect Rage Click (3+ rapid clicks in <= 1.2s within 25px radius)
        recentClicks = recentClicks.filter { now.timeIntervalSince($0.time) < 1.2 }
        recentClicks.append((now, location))
        var frictionFlag: String? = nil
        let closeClicks = recentClicks.filter { hypot($0.point.x - location.x, $0.point.y - location.y) < 25.0 }
        if closeClicks.count >= 3 {
            let duration = String(format: "%.1f", now.timeIntervalSince(closeClicks.first!.time))
            frictionFlag = "Rage Click (\(closeClicks.count) clicks in \(duration)s on '\(element.title ?? element.role)')"
        }
        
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
            isRedacted: false,
            dwellDuration: dwell,
            frictionFlag: frictionFlag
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
        let now = Date()
        let dwell = now.timeIntervalSince(lastUserActionTime)
        lastUserActionTime = now
        
        let action = ObservedAction(
            eventType: .audioTranscribed,
            appName: appName,
            windowTitle: windowTitle,
            element: UIElementMetadata(role: "AudioSpeech", title: source),
            payload: "Spoken Speech: \"\(text)\"",
            visualAssetPath: visualPath,
            isRedacted: isRedacted,
            dwellDuration: dwell
        )
        handleCommittedAction(action)
    }
    
    // MARK: - ClipboardObserverDelegate (Copy / Paste Data Transfer)
    
    public func didDetectClipboardCopy(content: String, isRedacted: Bool) {
        let (appName, _, windowTitle) = currentAppContext()
        let visualPath = visualFrameObserver.captureVisualState(vaultURL: vaultWriter.vaultURL)
        let now = Date()
        let dwell = now.timeIntervalSince(lastUserActionTime)
        lastUserActionTime = now
        
        let action = ObservedAction(
            eventType: .clipboardCopy,
            appName: appName,
            windowTitle: windowTitle,
            element: UIElementMetadata(role: "Clipboard", title: "NSPasteboard"),
            payload: "Copied: \"\(content)\"",
            visualAssetPath: visualPath,
            isRedacted: isRedacted,
            dwellDuration: dwell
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
        
        let now = Date()
        let dwell = now.timeIntervalSince(lastUserActionTime)
        lastUserActionTime = now
        
        recentContextSwitches = recentContextSwitches.filter { now.timeIntervalSince($0) < 15.0 }
        recentContextSwitches.append(now)
        var frictionFlag: String? = nil
        if recentContextSwitches.count >= 4 {
            frictionFlag = "Context Thrashing (\(recentContextSwitches.count) window/app shifts in 15s)"
        }
        
        let visualPath = visualFrameObserver.captureVisualState(vaultURL: vaultWriter.vaultURL, force: true)
        let payload = url != nil ? "URL: \(url!)" : "Window Title: \(windowTitle)"
        
        let action = ObservedAction(
            eventType: .screenContext,
            appName: appName,
            windowTitle: windowTitle,
            element: focusedElement,
            payload: payload,
            visualAssetPath: visualPath,
            isRedacted: false,
            dwellDuration: dwell,
            frictionFlag: frictionFlag
        )
        handleCommittedAction(action)
    }
    
    // MARK: - On-Screen Visible Text (Apple Vision OCR)
    
    private func handleExtractedScreenText(_ text: String, assetPath: String) {
        let (appName, bundleId, windowTitle) = currentAppContext()
        
        // 1. Blacklist check (e.g. password managers)
        if privacy.isAppBlacklisted(bundleId: bundleId, appName: appName) {
            return
        }
        
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        
        // 2. Deduplication check: Avoid recording exact identical OCR dumps
        if trimmed == lastExtractedOCRText {
            return
        }
        lastExtractedOCRText = trimmed
        
        // 3. Privacy redaction
        let (sanitizedText, wasModified) = privacy.sanitizeText(trimmed)
        
        let now = Date()
        let dwell = now.timeIntervalSince(lastUserActionTime)
        lastUserActionTime = now
        
        let action = ObservedAction(
            eventType: .onScreenText,
            appName: appName,
            windowTitle: windowTitle,
            element: UIElementMetadata(role: "ScreenOCR", title: "Apple Vision Engine"),
            payload: sanitizedText,
            visualAssetPath: assetPath,
            isRedacted: wasModified,
            dwellDuration: dwell
        )
        
        handleCommittedAction(action)
    }
    
    private func handleCommittedAction(_ action: ObservedAction) {
        vaultWriter.appendAction(action)
        dataEngine.ingest(action)
        
        // Terminal feedback
        let timeStr = DateFormatter.localizedString(from: action.timestamp, dateStyle: .none, timeStyle: .medium)
        var detail = action.element.role
        if let title = action.element.title, !title.isEmpty {
            detail += " \"\(title)\""
        }
        if let payload = action.payload {
            if action.eventType == .onScreenText {
                let singleLine = payload.replacingOccurrences(of: "\n", with: " ")
                let snippet = singleLine.count > 120 ? String(singleLine.prefix(120)) + "..." : singleLine
                detail += " -> [\(payload.count) chars] \"\(snippet)\""
            } else {
                detail += " -> \(payload)"
            }
        }
        if let visual = action.visualAssetPath {
            detail += " [📸 \(visual)]"
        }
        if let dwell = action.dwellDuration, dwell >= 5.0 {
            detail += " [⏱️ \(String(format: "%.1f", dwell))s deliberation]"
        }
        if let rev = action.revisionCount, rev > 0 {
            detail += " [✏️ \(rev) revisions]"
        }
        if let friction = action.frictionFlag {
            detail += " [⚠️ \(friction)]"
        }
        print("[\(timeStr)] [\(action.appName)] \(action.eventType.rawValue.uppercased()) | \(detail)")
    }
}
