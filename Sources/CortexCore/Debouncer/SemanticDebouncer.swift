import Foundation
import CoreGraphics

public final class SemanticDebouncer: @unchecked Sendable {
    private let lock = NSLock()
    
    // Typing state
    private var typingBuffer: String = ""
    private var currentTypingElement: UIElementMetadata?
    private var currentTypingAppName: String = ""
    private var currentTypingWindowTitle: String = ""
    private var lastTypingTimestamp: Date = Date()
    private var typingStartTime: Date?
    private var deletedCharactersCount: Int = 0
    private var typingTimer: Timer?
    
    // Scroll state
    private var accumulatedScrollDeltaY: Int = 0
    private var currentScrollElement: UIElementMetadata?
    private var currentScrollAppName: String = ""
    private var currentScrollWindowTitle: String = ""
    private var lastScrollTimestamp: Date = Date()
    private var scrollTimer: Timer?
    
    public var onActionCommitted: (@Sendable (ObservedAction) -> Void)?
    
    public init() {}
    
    deinit {
        typingTimer?.invalidate()
        scrollTimer?.invalidate()
    }
    
    // MARK: - Typing Management
    
    public func handleKeyPress(
        character: String,
        keyCode: Int64,
        element: UIElementMetadata,
        appName: String,
        windowTitle: String
    ) {
        lock.lock()
        defer { lock.unlock() }
        
        // Check if focus or app changed
        if currentTypingAppName != appName || currentTypingWindowTitle != windowTitle {
            flushTypingBufferLocked()
            currentTypingAppName = appName
            currentTypingWindowTitle = windowTitle
            currentTypingElement = element
        }
        
        if typingStartTime == nil {
            typingStartTime = Date()
        }
        
        // Enter (36) or Tab (48) key triggers immediate flush
        if keyCode == 36 || keyCode == 48 {
            if !character.isEmpty && character != "\r" && character != "\n" {
                typingBuffer.append(character)
            }
            flushTypingBufferLocked()
            return
        }
        
        // Backspace (51)
        if keyCode == 51 {
            deletedCharactersCount += 1
            if !typingBuffer.isEmpty {
                typingBuffer.removeLast()
            }
        } else if !character.isEmpty && character != "\u{1b}" { // ignore escape
            typingBuffer.append(character)
        }
        
        lastTypingTimestamp = Date()
        currentTypingElement = element
        
        // Reset idle timer (1.2s timeout)
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.typingTimer?.invalidate()
            self.typingTimer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: false) { [weak self] _ in
                self?.flushTypingBuffer()
            }
        }
    }
    
    public func flushTypingBuffer() {
        lock.lock()
        defer { lock.unlock() }
        flushTypingBufferLocked()
    }
    
    private func flushTypingBufferLocked() {
        guard !typingBuffer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            typingBuffer = ""
            deletedCharactersCount = 0
            typingStartTime = nil
            return
        }
        
        let rawText = typingBuffer
        let revisions = deletedCharactersCount
        let duration = typingStartTime.map { Date().timeIntervalSince($0) }
        
        typingBuffer = ""
        deletedCharactersCount = 0
        typingStartTime = nil
        typingTimer?.invalidate()
        typingTimer = nil
        
        let element = currentTypingElement ?? UIElementMetadata()
        let app = currentTypingAppName
        let window = currentTypingWindowTitle
        
        let (sanitizedText, wasRedacted) = PrivacyFilter.shared.sanitizeText(rawText)
        let friction = revisions >= 6 ? "High Revision (\(revisions) backspaces before submit)" : nil
        
        let action = ObservedAction(
            timestamp: lastTypingTimestamp,
            eventType: .textInput,
            appName: app,
            windowTitle: window,
            element: element,
            payload: sanitizedText,
            isRedacted: wasRedacted,
            dwellDuration: duration,
            revisionCount: revisions > 0 ? revisions : nil,
            frictionFlag: friction
        )
        
        if let callback = onActionCommitted {
            DispatchQueue.global(qos: .utility).async {
                callback(action)
            }
        }
    }
    
    // MARK: - Scroll Management
    
    public func handleScroll(
        deltaY: Int,
        element: UIElementMetadata,
        appName: String,
        windowTitle: String
    ) {
        lock.lock()
        defer { lock.unlock() }
        
        accumulatedScrollDeltaY += deltaY
        currentScrollElement = element
        currentScrollAppName = appName
        currentScrollWindowTitle = windowTitle
        lastScrollTimestamp = Date()
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.scrollTimer?.invalidate()
            self.scrollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
                self?.flushScrollBuffer()
            }
        }
    }
    
    public func flushScrollBuffer() {
        lock.lock()
        defer { lock.unlock() }
        
        guard accumulatedScrollDeltaY != 0 else { return }
        
        let totalDelta = accumulatedScrollDeltaY
        accumulatedScrollDeltaY = 0
        scrollTimer?.invalidate()
        scrollTimer = nil
        
        let element = currentScrollElement ?? UIElementMetadata()
        let app = currentScrollAppName
        let window = currentScrollWindowTitle
        
        let direction = totalDelta > 0 ? "up" : "down"
        let payload = "Scrolled \(direction) (delta: \(abs(totalDelta)))"
        
        let action = ObservedAction(
            timestamp: lastScrollTimestamp,
            eventType: .mouseScroll,
            appName: app,
            windowTitle: window,
            element: element,
            payload: payload,
            isRedacted: false
        )
        
        if let callback = onActionCommitted {
            DispatchQueue.global(qos: .utility).async {
                callback(action)
            }
        }
    }
}
