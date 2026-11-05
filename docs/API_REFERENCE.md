# Cortex OS: Swift API & Protocol Reference

> **Complete architectural reference for internal modules, protocols, and data models across all Cortex OS layers.**

---

## 📦 Package Dependency Hierarchy

```text
CortexApp (Executable) / ObserverEngine (Daemon CLI)
   │
   ├─► Layer3_UnderstandingEngine
   │      │
   │      ├─► Layer2_DataEngine
   │      │      │
   │      │      └─► CortexCore
   │      │
   │      └─► CortexCore
   │
   ├─► Layer1_ObserverEngine (WhisperKit, Vision, CoreGraphics)
   │      │
   │      ├─► Layer2_DataEngine
   │      └─► CortexCore
   │
   └─► CortexCore (Foundation Models, Config, Privacy)
```

---

## 1. `CortexCore` Foundation Models & APIs

### `ObservedAction` (`Sources/CortexCore/Models/ObservedEvent.swift`)
The canonical atomic event struct passed across all layers.

```swift
public struct ObservedAction: Codable, Sendable, Identifiable {
    public let id: UUID
    public let timestamp: Date
    public let eventType: EventType
    public let appName: String
    public let windowTitle: String
    public let element: UIElementMetadata
    public let payload: String?
    public let visualAssetPath: String?
    public let isRedacted: Bool
    public let contextDescription: String?
    public let outcomeDescription: String?
    public let dwellDuration: TimeInterval?
    public let revisionCount: Int?
    public let frictionFlag: String?
}
```

### `EventType` Enum
```swift
public enum EventType: String, Codable, Sendable {
    case mouseClick = "mouse_click"
    case mouseDoubleClick = "mouse_double_click"
    case mouseRightClick = "mouse_right_click"
    case mouseMiddleClick = "mouse_middle_click"
    case mouseDrag = "mouse_drag"
    case mouseScroll = "mouse_scroll"
    case textInput = "text_input"
    case keyShortcut = "key_shortcut"
    case appSwitched = "app_switched"
    case windowFocused = "window_focused"
    case screenContext = "screen_context"
    case accessoryChanged = "accessory_changed"
    case clipboardCopy = "clipboard_copy"
    case systemPresence = "system_presence"
    case fileDownloaded = "file_downloaded"
    case audioTranscribed = "audio_transcribed"
    case onScreenText = "on_screen_text"
}
```

### `PrivacyFilter` (`Sources/CortexCore/Privacy/PrivacyFilter.swift`)
```swift
public struct PrivacyFilter: Sendable {
    public static let shared = PrivacyFilter()
    
    /// Returns true if target application is blacklisted (e.g., 1Password, Keychain)
    public func isAppBlacklisted(bundleId: String?, appName: String) -> Bool
    
    /// Returns true if UI element is a secure password text field
    public func isSecureInput(element: UIElementMetadata) -> Bool
    
    /// Masks credit cards, SSNs, API tokens, and authorization headers in plain text
    public func sanitizeText(_ input: String) -> (sanitized: String, wasModified: Bool)
}
```

---

## 2. `Layer1_ObserverEngine` Sensor Daemon

### `ObserverEngine` (`Sources/Layer1_ObserverEngine/Core/ObserverEngine.swift`)
Central coordinator for all sensor listeners.
```swift
public final class ObserverEngine: @unchecked Sendable {
    public static let shared = ObserverEngine()
    
    /// Starts all input, screen, audio, clipboard, presence, and peripheral observers
    public func start() -> Bool
    
    /// Pauses all sensors
    public func stop()
}
```

### `AccessibilityInspector` (`Sources/Layer1_ObserverEngine/Permissions/AccessibilityInspector.swift`)
Queries macOS accessibility trees in $< 0.2\text{ms}$.
```swift
public final class AccessibilityInspector: @unchecked Sendable {
    public static let shared = AccessibilityInspector()
    
    /// Queries UI element at screen coordinates (x, y)
    public func inspectElement(at point: CGPoint) -> UIElementMetadata
    
    /// Inspects the currently focused UI element
    public func inspectFocusedElement() -> UIElementMetadata
}
```

---

## 3. `Layer2_DataEngine` Indexing & Storage

### `TemporalRingBuffer` (`Sources/Layer2_DataEngine/Index/TemporalRingBuffer.swift`)
High-speed Tier-1 RAM buffer with $O(\log N)$ binary search queries.
```swift
public final class TemporalRingBuffer: @unchecked Sendable {
    public init(capacity: Int = 25_000)
    
    /// Inserts action maintaining chronological timestamp order
    public func append(_ action: ObservedAction)
    
    /// Nanosecond O(log N) time-slice range query
    public func query(from startDate: Date, to endDate: Date) -> [ObservedAction]
    
    /// Returns actions within the most recent duration window (e.g. 15 minutes)
    public func recent(duration: TimeInterval) -> [ObservedAction]
}
```

### `DataQueryAPI` (`Sources/Layer2_DataEngine/Query/DataQueryAPI.swift`)
Unified facade bridging Tier-1 RAM and Tier-2 SQLite disk.
```swift
public final class DataQueryAPI: @unchecked Sendable {
    /// Queries recent events, trying Tier-1 RAM first before falling back to SQLite
    public func queryRecent(duration: TimeInterval) -> [ObservedAction]
    
    /// BM25 ranked full-text search across payloads, OCR text, and window titles
    public func searchFullText(query: String, limit: Int = 50) -> [SearchResult]
}
```

---

## 4. `Layer3_UnderstandingEngine` Cognitive Reasoning

### `UnderstandingEngine` (`Sources/Layer3_UnderstandingEngine/Core/UnderstandingEngine.swift`)
Evaluates sliding telemetry windows to produce the live `CognitiveProfile`.
```swift
public final class UnderstandingEngine: @unchecked Sendable {
    public static let shared = UnderstandingEngine()
    
    /// Evaluates user cognitive state across all mental dimensions
    public func evaluateCurrentState(windowMinutes: Double = 30.0) -> CognitiveProfile
    
    /// Generates an instant 3-bullet Cognitive Warmup briefing ("Where Was I?")
    public func generateCognitiveWarmup(windowMinutes: Double = 60.0) -> CognitiveWarmupBriefing
}
```

### `CognitiveProfile` (`Sources/Layer3_UnderstandingEngine/Models/CognitiveProfile.swift`)
```swift
public struct CognitiveProfile: Sendable {
    public let timestamp: Date
    public let mood: MoodAssessment                 // Flow, Frustrated, Calm, Hesitant
    public let health: HealthAssessment             // Fatigue level, late-night, dwell slowdown
    public let topicConfidences: [TopicConfidence]  // Topic familiarity & mastery
    public let intent: CurrentIntentState           // Primary mission, active task, blockers
    public let focus: FocusMetrics                  // Deep flow vs. fragmented vs. rabbit-hole
    public let cognitiveLoad: CognitiveLoadMetrics  // Saturation, friction, error density
    public let meetingDynamics: MeetingMetrics      // Talk/listen ratio, commitments
    public let indecision: IndecisionMetrics        // Ping-pong tab switches, decision nudges
    public let workingMemory: WorkingMemoryState    // Active files, URLs, docs in mind
    public let warmupBriefing: CognitiveWarmupBriefing
    public let activeCausalChains: [CausalChain]    // Trigger → Research → Fix chains
    public let actionableAlerts: [String]
}
```

---

## 5. `CortexApp` Application State

### `CortexAppState` (`Sources/CortexApp/State/CortexAppState.swift`)
Reactive `@Observable` state driving the SwiftUI desktop UI.
```swift
@MainActor
public final class CortexAppState: ObservableObject {
    @Published public var activeTab: NavigationTab = .now
    @Published public var searchQuery: String = ""
    @Published public var synthesizedRecallAnswer: SynthesizedRecallAnswer?
    @Published public var detectedAutomations: [RepeatedTaskPattern] = []
    @Published public var cognitiveProfile: CognitiveProfile?
    @Published public var isObserving: Bool = true
    
    public func refreshCognitiveState()
    public func executeRecallSearch(query: String)
}
```

