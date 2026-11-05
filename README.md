# Cortex OS: Cognitive Second Brain & Telemetry Platform

A native macOS Cognitive Telemetry, Understanding, and Personal Operating System that observes user interactions, sanitizes sensitive data on-device, indexes all actions in nanosecond memory and SQLite FTS5, and renders a native Apple desktop application with live cognitive state and automation insights.

---

## 🏗️ Architecture & Layer Organization

Cortex OS is architected into clean, modular layers:

```text
Sources/
├── CortexCore/                     # Shared Foundation Models, Config & Zero-Knowledge Privacy
│   ├── Config/                     # .cortex_config.json loader, settings & auto-save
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
├── CortexApp/                      # Native Apple Desktop Application (SwiftUI + AppKit)
│   ├── Components/                 # LivingEmojiView, MetricCard, TimeHorizonPicker, VisualEffectView
│   ├── State/                      # CortexAppState, AutomationDetector (ROI Calculator)
│   └── Views/                      # PulseDashboard, Productivity, AutomationStudio, Meetings,
│                                   # CausalJournal, TotalRecall, Settings & Sidebar
│
└── ObserverEngine/                 # Standalone Executable Daemon CLI Runner
    ├── Info.plist                  # Entitlements & TCC strings
    └── main.swift                  # CLI entry point for daemon
```

---

## 🚀 How to Run

### 1. Launch the Native Cortex OS Desktop Application
To launch the full macOS Liquid Glass Desktop Application with the Living Emoji, Automation ROI Studio, and Productivity Ledger:
```bash
./scripts/run_app.sh
```
*(Or run via `swift run CortexApp`)*

### 2. Interactive Terminal Dev Mode
To inspect real-time multilingual Whisper speech transcription and event streams directly in the terminal:
```bash
./scripts/run_dev.sh
```

### 3. Run Service in Background (LaunchAgent)
```bash
./scripts/install_service.sh
./scripts/cortex_service.sh status
./scripts/cortex_service.sh logs
```

### 4. Run Automated Test Suite
```bash
swift test
```
*(All 19 unit tests pass in ~0.03s).*
