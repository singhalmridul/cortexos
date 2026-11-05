# Cortex OS: Technical Architecture & System Specification

> **A native macOS Cognitive Architecture that continuously observes user interactions, compiles human decisions into structured Markdown memory on GitHub, clones workflows into autonomous agents, and predicts operational KPIs.**

---

## 1. System Philosophy & Non-Negotiable Tenets

Cortex OS is built upon five foundational engineering principles:

1. **Sub-0.2ms Ingestion Overhead**: Global hooks (`CGEventTap`) and accessibility tree queries (`AXUIElement`) must never block the main user thread or noticeably affect macOS UI responsiveness.
2. **Zero-Knowledge Sanitization**: Telemetry is sanitized in memory at ingestion time. No unredacted passwords, credentials, credit cards, or private tokens ever reach SQLite, Markdown, or Git.
3. **Dual-Tier Storage Architecture**: Recent events are held in volatile RAM for nanosecond range queries; historical actions are batched into SQLite Write-Ahead Logging (WAL) and append-only Markdown files.
4. **Deterministic Cognitive Reasoning**: Cognitive profiles (Flow, Fatigue, Saturated Load, Intent) are computed through mathematical telemetry analysis (dwell decay, revision surge velocity, context switch rates) without heavy external model overhead.
5. **Obsidian-Ready Data Sovereignty**: All actions and playbooks are compiled into Markdown with `[[Wikilinks]]`, giving the user permanent ownership of their data graph.

---

## 2. Multi-Layer Component Overview

```text
Sources/
├── CortexCore/                     # Layer 0: Shared Models, Config & Zero-Knowledge Privacy
│   ├── Config/                     # .cortex_config.json loader & validation
│   ├── Debouncer/                  # Semantic typing & scroll coalescers
│   ├── Models/                     # ObservedAction, EventType, UIElementMetadata, ActionEpisode
│   ├── Privacy/                    # 3-Stage on-device PII, API key & password masking
│   ├── Storage/                    # Append-only Markdown vault writer with Obsidian wikilinks
│   └── Sync/                       # GitHub private vault auto-sync engine & REST API client
│
├── Layer1_ObserverEngine/          # Layer 1: Sensor & Ingestion Daemon
│   ├── Audio/                      # Microphone, System Audio, VAD & Local WhisperKit
│   ├── Input/                      # Clicks, keystrokes & scroll capture (CGEventTap)
│   ├── Screen/                     # Active windows, URLs, visual frames & Apple Vision OCR
│   ├── System/                     # Hardware accessories, clipboard, downloads, presence
│   └── Permissions/                # macOS TCC privileges & AXUIElement inspector
│
├── Layer2_DataEngine/              # Layer 2: Fast Indexing & Sub-Millisecond Retrieval
│   ├── Core/                       # Central coordinator & 250ms batch commit pipeline
│   ├── Index/                      # TemporalRingBuffer (O(log N) RAM binary search), FTS5 engine
│   ├── Storage/                    # SQLite WAL database connection, Schema, EventStorage
│   └── Query/                      # Unified DataQueryAPI (RAM nanoseconds + SQLite microseconds)
│
├── Layer3_UnderstandingEngine/     # Layer 3: Cognitive Understanding & State Reasoning
│   ├── Models/                     # CognitiveProfile, MoodAssessment, HealthAssessment
│   ├── Focus/                      # Deep work vs. fragmented vs. rabbit-hole detector
│   ├── Health/                     # FatigueDetector (session length, late-night, dwell, coughs)
│   ├── Mood/                       # MoodAnalyzer (flow vs. frustration from backspaces/thrashing)
│   ├── Load/                       # CognitiveLoadEstimator (re-reading oscillations, error density)
│   ├── Intent/                     # IntentSynthesizer (primary mission, active task, blocker extraction)
│   ├── Meeting/                    # MeetingDynamicsAnalyzer (talk/listen ratio, commitments)
│   ├── Causal/                     # CausalEventLinker (error trigger → research → code fix)
│   └── Warmup/                     # CognitiveWarmupGenerator ("Where Was I?" 3-bullet instant resumption)
│
└── CortexApp/                      # Native Apple Desktop Application (SwiftUI + AppKit)
    ├── Components/                 # LivingEmojiView, MetricCard, TimeHorizonPicker, CortexTheme
    ├── State/                      # CortexAppState, AutomationDetector, RecallAnswerSynthesizer
    └── Views/                      # PulseDashboard, NowDashboard, TotalRecall, AutomationStudio,
                                    # Meetings, Timeline, CausalJournal, PrivacyVault, Settings
```

---

## 3. Data Flow & Subsystem Mechanics

### 3.1 Layer 1: Ingestion & Debouncing
1. **Low-Level Event Tap**: `EventTapService` establishes a Mach port via `CGEventTapCreate(kCGHIDEventTap, ...)`.
2. **Accessibility Inspection**: On mouse clicks, `AccessibilityInspector` queries the active window's `AXUIElement` hierarchy in $< 0.2\text{ms}$ to extract:
   - Control role (`AXButton`, `AXTextField`, `AXLink`)
   - Text label (`AXTitle`, `AXDescription`)
   - Value and input flags (`AXIsSecureTextInput`)
3. **Semantic Debouncing**:
   - `SemanticDebouncer` holds typing streams in an active buffer.
   - Commits occur on: idle time $> 1.2\text{s}$, navigation keys (`Tab`, `Return`), or focus change.
   - Scroll events are coalesced over $500\text{ms}$ windows; when scrolling settles, viewport states are captured.
4. **Visual Frame Fallback**: If an application uses custom canvas rendering (Figma, Canva, WebGL), `VisualFrameObserver` triggers `ScreenCaptureKit` and Apple Vision Framework (`VNRecognizeTextRequest`) to extract visible text locally.
5. **Meeting Audio & VAD**: `AudioObserver` runs Voice Activity Detection (VAD) and feeds vocal segments into local `WhisperKit` running on the Apple Neural Engine.

---

### 3.2 Zero-Knowledge Privacy Pipeline

```mermaid
flowchart TD
    RAW["Raw Ingestion Event"] --> S1{"1. AXIsSecureTextInput == true?"}
    S1 -->|Yes| DROP["Drop Keystrokes Entirely\nLog: [Secure Input Focused]"]
    S1 -->|No| S2{"2. Blacklisted App / Domain?"}
    S2 -->|1Password, Signal, Chase, Keychain| PAUSE["Pause Observer Immediately\nZero Telemetry Logged"]
    S2 -->|Safe Application| S3["3. PII & Token Scrubber"]
    S3 --> MASK["Mask Sensitive Tokens:\n• Credit Cards → [REDACTED_CREDIT_CARD]\n• SSN → [REDACTED_SSN]\n• API Keys (sk-, ghp_) → [REDACTED_API_KEY]\n• Bearer Tokens → [REDACTED_BEARER_TOKEN]"]
    MASK --> CLEAN["Clean Sanitized Event\n(Handed to DataEngine)"]
```

---

### 3.3 Layer 2: Fast Indexing & Sub-Millisecond Retrieval

Cortex OS employs a **dual-tier storage strategy**:

```mermaid
flowchart LR
    IN["Sanitized Action"] --> T1["Tier-1: TemporalRingBuffer\n(25,000 Events in RAM)"]
    IN --> PENDING["250ms Batch Buffer\n(Threshold >= 50 actions)"]
    PENDING -->|Single WAL Transaction| T2["Tier-2: SQLite WAL Database\n(events table + FTS5 index)"]
    
    Q["Query (e.g. last 15 min)"] --> API["DataQueryAPI"]
    API -->|1. Try RAM First (< 50ns)| T1
    API -->|2. Fallback to Disk (< 2ms)| T2
```

1. **Tier-1 In-Memory Ring Buffer (`TemporalRingBuffer.swift`)**:
   - Holds the 25,000 most recent events in strict chronological order.
   - Range queries execute in **nanoseconds** using binary search ($O(\log N)$) without disk I/O.
2. **Tier-2 SQLite Write-Ahead Logging (`DatabaseConnection.swift`)**:
   - Batches commits every $250\text{ms}$ or when the queue reaches 50 events.
   - Synchronizes an `events_fts` FTS5 virtual table for lightning-fast full-text keyword and prefix queries.
3. **Unified `DataQueryAPI`**:
   - Seamlessly queries RAM first; if the requested window exceeds in-memory history, it automatically merges results from SQLite disk storage.

---

### 3.4 Layer 3: Cognitive Understanding & State Reasoning

Layer 3 compiles sliding telemetry windows into a dynamic `CognitiveProfile`:

| Module | Observed Micro-Behaviors | Synthesized State |
| :--- | :--- | :--- |
| **`FocusAnalyzer`** | App switches/hour, sustained editing duration, non-task navigation | Deep Flow ($\le 2/\text{hr}$), Steady, Fragmented ($> 8/\text{min}$), Rabbit Hole |
| **`MoodAnalyzer`** | Backspace velocity, context thrashing rate, sentiment error tokens | Flow (cadence smooth), Hesitant (hedging), Frustrated (error surge) |
| **`FatigueDetector`** | Keystroke dwell slowdown decay, circadian hours (12 AM–6 AM), cough detection | Fresh, Moderate, Elevated, Exhausted |
| **`CognitiveLoadEstimator`** | Re-reading scroll oscillations, syntax error density, rapid window cycling | Low, Optimal, High, Saturated |
| **`IntentSynthesizer`** | Active code file, active document, browser search queries | Primary Mission, Active Task, Blocker |
| **`CausalEventLinker`** | Crash in terminal $\rightarrow$ documentation search $\rightarrow$ code file modification | Causal Action Episode (Trigger $\rightarrow$ Research $\rightarrow$ Fix) |
| **`CognitiveWarmupGenerator`** | Most recent active files, git status, failing tests | 3-bullet "Where Was I?" resumption briefing |

---

### 3.5 Layer 4: Presentation Layer & Apple Design System

The desktop interface (`CortexApp`) is implemented in pure SwiftUI and AppKit:
- **Materials**: `NSVisualEffectView` with `.hudWindow` and `.ultraThinMaterial`.
- **The Living Emoji (`LivingEmojiView.swift`)**: A responsive cognitive face that visually mirrors mental flow, cognitive saturation, and fatigue.
- **The Floating Command HUD (`CommandHUDView.swift`)**: Spotlight-style omnibar summoned from anywhere with `⌘ + Shift + Space`.
- **Total Recall (`RecallAnswerSynthesizer.swift`)**: Natural language query synthesis over screen, speech, clipboard, and file moments in $< 50\text{ms}$.
- **Automation Studio (`AutomationDetector.swift`)**: Automatic detection of repeated loops ($\ge 3\times$), Mermaid flowchart generation, and ROI dollar/hour savings calculators.

---

## 4. Hardware Requirements & Performance Metrics

- **Platform**: macOS 14.0+ (Sonoma, Sequoia)
- **Architecture**: Apple Silicon (M1/M2/M3/M4)
- **Idle CPU**: $< 0.4\%$
- **Active Memory (Daemon)**: $\approx 84\text{ MB}$
- **RAM Query Latency**: $< 50\text{ ns}$
- **FTS5 Search Latency**: $< 2\text{ ms}$
- **Zero Disk Thrash**: 250ms batched commits in SQLite WAL mode

