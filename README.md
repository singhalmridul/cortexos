<div align="center">

# Cortex OS
### *Your Mac, with a memory.*

<p align="center">
  <img src="Cortex-OS-Logo-Kit/png/AppIcon-macOS-256.png" alt="Cortex OS Icon" width="128" height="128" />
</p>

<p align="center">
  A native macOS Cognitive Telemetry, Understanding, and Personal Operating System that quietly observes user interactions, sanitizes sensitive data on-device before anything touches disk, indexes all activity into nanosecond in-memory buffers and SQLite FTS5, and compiles daily work into sovereign Markdown vaults you own.
</p>

<p align="center">
  <a href="https://singhalmridul.github.io/cortexos/"><img src="https://img.shields.io/badge/Live%20Demo-Website-informational?style=for-the-badge&logo=safari&logoColor=white" alt="Live Website"></a>
  <a href="https://www.apple.com/macos"><img src="https://img.shields.io/badge/macOS-14.0%2B%20Sonoma%20%2F%20Sequoia-000000?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14+"></a>
  <a href="https://swift.org"><img src="https://img.shields.io/badge/Swift-5.10%2B-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 5.10+"></a>
  <a href="https://github.com/singhalmridul/cortexos"><img src="https://img.shields.io/badge/Apple%20Silicon-M1%20%2F%20M2%20%2F%20M3%20%2F%20M4-black?style=for-the-badge&logo=apple" alt="Apple Silicon"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-blue.svg?style=for-the-badge" alt="MIT License"></a>
  <a href="SECURITY.md"><img src="https://img.shields.io/badge/Privacy-Zero--Knowledge%20On--Device-success?style=for-the-badge&logo=shield" alt="Zero-Knowledge Privacy"></a>
</p>

---

[Live Website](https://singhalmridul.github.io/cortexos/) •
[Setup Guide](docs/SETUP_GUIDE.md) •
[Features](#-key-capabilities) •
[Architecture](#-system-architecture) •
[Tech Stack](docs/TECH_STACK.md) •
[Privacy Shield](#-zero-knowledge-privacy-by-construction) •
[Quick Start](#-quick-start--how-to-run) •
[Keyboard Shortcuts](#-keyboard-shortcuts) •
[Documentation](#-documentation--knowledge-base) •
[Collaborators](#-authors--core-collaborators)

---

</div>

## 💡 Why Cortex OS?

Knowledge work suffers from massive cognitive loss:
- **The Context-Switching Tax**: Getting back to work after an interruption takes an average of **15 to 23 minutes** to remember *"Where was I? What test was failing? Which tab had that snippet?"*
- **Fleeting Knowledge**: Decisions made in spontaneous conversations, terminal debugging sessions, or research tabs disappear into unindexed buffers.
- **Repetitive Busywork**: People repeat identical cross-app loops (e.g., copying invoice rows from spreadsheets into accounting portals) dozens of times per week with no automated way to codify them into reliable agents.
- **The Surveillance Trap**: Traditional tools are either intrusive corporate spyware or passive window timers.

**Cortex OS provides a sovereign, intelligent alternative.** It sits quietly in your menu bar, observes your workflow with $< 0.4\%$ CPU usage, redacts every secret on your Mac before saving, and gives you your memory back the second you ask.

---

## ✨ Key Capabilities

| Capability | What It Does for You |
| :--- | :--- |
| **Pick Up Where You Left Off** | Step away for coffee or return the next morning and get an instant 3-bullet **Cognitive Warmup** briefing (Focus, Failing Test/Status, Next Step) plus 1-click workspace restoration. |
| **Total Recall** | Ask in plain words for any link, quote, screen text, audio clip, or file from your day. Sub-50ms natural language answers with exact timestamps and source chips. |
| **Keep Every Promise** | Meeting calls (Zoom, Meet, Teams) are transcribed locally on Apple Neural Engine via **WhisperKit**. Automatically extracts commitments, action items, and talk/listen balance. |
| **Hand Off the Busywork** | Automatically detects repetitive loops ($\ge 3\times$), extracts Markdown SOP playbooks with Mermaid diagrams, and validates candidate agents in **Shadow Mode** ($\ge 98\%$ accuracy). |
| **Cognitive Well-Being** | Monitors mental flow, focus fragmentation, cognitive saturation, and physical fatigue (keystroke dwell slowdown, late-night hours, vocal acoustic strain). |
| **Sovereign Markdown Vault** | All memory is written as clean, append-only Markdown files with **Obsidian wikilinks** (`[[Xcode]]`, `[[AudioResampler.swift]]`) synced to your private GitHub repo. |

---

## 🏗️ System Architecture

Cortex OS is architected into four clean, decoupled layers:

```mermaid
flowchart TD
    subgraph L1["Layer 1: Sensor & Ingestion Daemon (LaunchDaemon)"]
        direction TB
        CG["CGEventTap (Clicks, Keys, Scrolls)"]
        AX["AXUIElement (Accessibility Tree < 0.2ms)"]
        SC["ScreenCaptureKit & Vision OCR (Visual Diffs)"]
        AU["Audio Observer & WhisperKit (VAD & Local Transcription)"]
        SYS["System Observers (Clipboard, Downloads, Displays, Presence)"]
    end

    subgraph PRIV["Zero-Knowledge Privacy Shield"]
        RED["3-Stage On-Device Filter\n1. AXIsSecureTextInput Masking\n2. App & Domain Blacklist\n3. Local PII & API Key Regex Scrubber"]
    end

    subgraph L2["Layer 2: Fast Indexing & Sub-Millisecond Retrieval Engine"]
        direction TB
        RB[("Tier-1 Temporal Ring Buffer\n25k Events in RAM\nO(log N) Binary Search (< 50ns)")]
        FLUSH["250ms Batch Commit Pipeline"]
        SQL[("Tier-2 SQLite WAL DB\nRelational Schema & FTS5 Index (< 2ms)")]
        API["Unified DataQueryAPI"]
    end

    subgraph L3["Layer 3: Cognitive Understanding & State Reasoning"]
        direction TB
        FOCUS["FocusAnalyzer (Deep Work vs. Rabbit Holes)"]
        MOOD["MoodAnalyzer (Flow vs. Frustration)"]
        HEALTH["FatigueDetector (Circadian, Dwell Slowdown, Coughs)"]
        LOAD["CognitiveLoadEstimator (Re-reading Oscillations, Errors)"]
        INTENT["IntentSynthesizer & Working Memory Tracker"]
        WARMUP["CognitiveWarmupGenerator ('Where Was I?' Briefing)"]
        CAUSAL["CausalEventLinker (Trigger → Research → Fix)"]
        MEET["MeetingDynamicsAnalyzer (Commitments & Action Items)"]
    end

    subgraph APP["Layer 4: Native Liquid Glass Desktop Application"]
        direction TB
        HUD["Command HUD (⌘ + Shift + Space)"]
        NOW["Now Dashboard & Living Emoji"]
        REC["Total Recall (Natural Language Search)"]
        AUTO["Automation Studio & ROI Calculator"]
        JOURNAL["Causal Journal & Markdown Vault Explorer"]
    end

    CG & AX & SC & AU & SYS --> RED
    RED --> RB
    RED --> FLUSH --> SQL
    RB & SQL <--> API
    API --> FOCUS & MOOD & HEALTH & LOAD & INTENT & WARMUP & CAUSAL & MEET
    L3 --> NOW & HUD & REC & AUTO & JOURNAL
```

### Layer Map & Source Directory

```text
Sources/
├── CortexCore/                     # Shared Foundation Models, Config & Zero-Knowledge Privacy
│   ├── Config/                     # .cortex_config.json loader & settings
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
│   ├── Components/                 # LivingEmojiView, MetricCard, TimeHorizonPicker, CortexTheme
│   ├── State/                      # CortexAppState, AutomationDetector, RecallAnswerSynthesizer
│   └── Views/                      # PulseDashboard, NowDashboard, TotalRecall, AutomationStudio,
│                                   # Meetings, Timeline, CausalJournal, PrivacyVault, Settings
│
└── ObserverEngine/                 # Standalone Executable Daemon CLI Runner
    ├── Info.plist                  # Entitlements & TCC strings
    └── main.swift                  # CLI entry point for daemon
```

---

## 🛠️ Tech Stack at a Glance

For full architectural rationale and version specs, see **[docs/TECH_STACK.md](docs/TECH_STACK.md)**.

| Category | Technologies Used |
| :--- | :--- |
| **Core Systems Language** | **Swift 5.10+ / 6.x** (Native, memory-safe, Apple Silicon optimized with Swift Concurrency) |
| **UI & Visual Presentation** | **SwiftUI**, **AppKit**, **Combine**, Apple Liquid Glass materials (`NSVisualEffectView`) |
| **System Sensing & Ingestion** | **`CGEventTap`** (Mach ports), **`AXUIElement`** ($<0.2\text{ms}$ accessibility tree), **`ScreenCaptureKit`** |
| **On-Device Local AI & OCR** | **WhisperKit** (Argmax ASR on Apple Neural Engine), **Apple Vision Framework** (`VNRecognizeTextRequest`) |
| **Fast Indexing & Storage** | **`TemporalRingBuffer`** ($<50\text{ns}$ RAM binary search), **SQLite WAL** ($250\text{ms}$ batching), **FTS5** (BM25 full-text) |
| **Sovereign Vault & Sync** | **Obsidian Markdown** (with `[[Wikilinks]]`), **LibGit2 / Git 2.x** private GitHub synchronization |
| **Diagnostics & Service Mgmt** | **`SMAppService`**, **`launchd`** LaunchAgents, **`doctor.sh`** diagnostic CLI |

---

## 🔒 Zero-Knowledge Privacy by Construction

No unsanitized data ever touches disk or GitHub. Everything passes through a **3-stage on-device pipeline**:

```mermaid
flowchart LR
    RAW["Raw Event"] --> S1["Stage 1: Secure Input\n(AXIsSecureTextInput == true)"]
    S1 -->|Secure Field| DROP["Drop Keystrokes\nLog: [Password Obfuscated]"]
    S1 -->|Regular Field| S2["Stage 2: App & URL Blacklist\n(1Password, Keychain, Banking)"]
    S2 -->|Blacklisted| PAUSE["Pause Observer Entirely"]
    S2 -->|Safe| S3["Stage 3: Token & PII Scrubber\nMask SSN, Cards, API Keys"]
    S3 --> CLEAN["Clean Memory to Vault\n(SQLite + Markdown)"]
```

1. **Stage 1: Native Secure Field Interception**: When `AXIsSecureTextInput` is detected on a focused element, all keyboard logging is disabled; password characters never enter memory buffers.
2. **Stage 2: Application & Domain Blacklisting**: 1Password, Bitwarden, Apple Keychain Access, Signal, and customizable personal banking/payroll domains immediately pause the observer daemon.
3. **Stage 3: PII & Token Scrubber**: Scans text buffers with regex for credit cards, SSNs, API tokens (`sk-`, `ghp_`, AWS keys, bearer tokens) and replaces matches with `[REDACTED_API_KEY]`, `[REDACTED_CREDIT_CARD]`.

---

## ⚡ Performance Benchmarks

| Metric | Target SLA | Measured Performance |
| :--- | :--- | :--- |
| **Daemon CPU Usage** | $< 1.0\%$ | **$\mathbf{0.2\%\text{--}0.4\%}$ (Idle/Active)** |
| **Daemon Memory Footprint** | $< 150\text{ MB}$ | **$\mathbf{\approx 84\text{ MB}}$** |
| **Accessibility Tree Inspection** | $< 1.0\text{ ms}$ | **$\mathbf{< 0.2\text{ ms}}$ per element** |
| **Tier-1 RAM Ring Buffer Query** | $< 1.0\text{ µs}$ | **$\mathbf{< 50\text{ ns}}$ ($O(\log N)$ binary search)** |
| **Tier-2 SQLite FTS5 Search** | $< 10\text{ ms}$ | **$\mathbf{< 2\text{ ms}}$ (BM25 ranked)** |
| **Natural Language Recall Answer** | $< 250\text{ ms}$ | **$\mathbf{\approx 40\text{ ms}}$** |
| **Unit Test Suite Execution** | $< 1.0\text{ s}$ | **$\mathbf{0.03\text{ s}}$ (20 of 20 tests pass)** |

---

## 🚀 Quick Start & How to Run

### Prerequisites
- **Operating System**: macOS 14.0 (Sonoma) or macOS 15.0 (Sequoia)+
- **Hardware**: Apple Silicon (M1/M2/M3/M4) recommended for local WhisperKit Neural Engine acceleration
- **Toolchain**: Swift 5.10+ / Xcode 15.3+

### 1. Launch the Native Desktop Application
Launch the full macOS Liquid Glass Desktop Application with the Living Emoji, Automation ROI Studio, and Productivity Ledger:
```bash
./scripts/run_app.sh
```
*(Or run via `swift run CortexApp`)*

### 2. Interactive Terminal Dev Mode
Inspect real-time multilingual Whisper speech transcription and telemetry streams directly in your terminal:
```bash
./scripts/run_dev.sh
```

### 3. Run Service in Background (`LaunchDaemon` / `LaunchAgent`)
Install Cortex OS as a persistent background system service:
```bash
./scripts/install_service.sh
./scripts/cortex_service.sh status
./scripts/cortex_service.sh logs
```

### 4. Run Automated Test Suite
```bash
swift test
```
*(All 20 unit tests execute in ~0.03s)*.

---

## ⌨️ Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| **`⌘ + Shift + Space`** | Summon floating Spotlight-style **Command HUD** from any app |
| **`⌘ + K`** | Quick search / Ask Cortex inside the desktop application |
| **`⌘ + 0`** | Bring Cortex OS main window to front |
| **`⌘ + 1`** through **`⌘ + 8`** | Switch views (Now, Recall, Timeline, Agents, Meetings, Journal, Insights, Calendar) |
| **`Esc`** | Dismiss Command HUD or companion popover |

---

## 📂 Vault Structure & Obsidian Integration

Cortex OS automatically compiles all events into an append-only, human-readable **Markdown Vault** with zero merge conflicts:

```text
cortex-memory-vault/
├── episodes/                 # Immutable interaction sessions
│   └── 2026-10-27/
│       ├── ep_macbook01_14-20-03.md
│       └── ep_macbook01_15-00-41.md
├── playbooks/                # Extracted SOPs & decision templates
│   └── finance/
│       └── invoice_rows.md
├── daily_digests/            # Human-readable daily summaries
│   └── 2026-10-27.md
└── analytics/                # Behavioral telemetry & KPI signals
    └── 2026-10-27_metrics.json
```

Each episode file features frontmatter and Obsidian wikilinks:
```markdown
# Debug & fix · WhisperKit 48 kHz crash
device: macbook01 | started: 14:20:03 | duration: 18m
apps: [[Xcode]] [[Stack Overflow]] [[Terminal]]

## Trigger
- 14:20:03 Crash: EXC_BAD_ACCESS in AudioResampler.swift:88

## Research
- 14:22:40 Read: "AVAudioConverter sample-rate mismatch"
- 14:29:55 Typed: export OPENAI_API_KEY=[REDACTED_API_KEY]

## Fix
- 14:33:18 Edited AudioResampler.swift (+14 -6)
- 14:38:02 swift test — 20 of 20 passed
```

---

## 📖 Documentation & Knowledge Base

| Document | Purpose & Contents |
| :--- | :--- |
| **[docs/SETUP_GUIDE.md](docs/SETUP_GUIDE.md)** | **Zero-to-One Setup Guide**: Complete instructions to install, build, configure permissions, and run Cortex OS from scratch on any macOS system. |
| **[docs/TECH_STACK.md](docs/TECH_STACK.md)** | **Tech Stack & Inventory**: Detailed breakdown of every language, Apple API, machine learning model, database, and protocol used. |
| **[docs/FUNCTIONAL_SPECIFICATION.md](docs/FUNCTIONAL_SPECIFICATION.md)** | **Functional Knowledge**: Complete manual for all 10 desktop views, Command HUD (`⌘+Shift+Space`), Living Emoji, and workflows. |
| **[docs/API_REFERENCE.md](docs/API_REFERENCE.md)** | **Swift API Reference**: Complete interfaces, protocols, and data models across `CortexCore`, `ObserverEngine`, `DataEngine`, and `UnderstandingEngine`. |
| **[ARCHITECTURE.md](ARCHITECTURE.md)** | **Technical Architecture**: Subsystem blueprints, Mach port event taps, binary search ring buffers, and cognitive formulas. |
| **[CORTEX_SYSTEM_SPECIFICATION.md](CORTEX_SYSTEM_SPECIFICATION.md)** | **Enterprise Fleet Specification**: MDM `.mobileconfig` payloads, Jamf/Kandji deployment, and agent staging pipeline. |
| **[scripts/doctor.sh](scripts/doctor.sh)** | **Environment Diagnostic Doctor**: Run `./scripts/doctor.sh` to automatically verify toolchains, permissions, and test suites. |
| **[CONTRIBUTING.md](CONTRIBUTING.md)** | Contribution guide, code standards, and pull request checklist. |
| **[SECURITY.md](SECURITY.md)** | Security policy, vulnerability reporting, and Zero-Knowledge verification guarantees. |
| **[LICENSE](LICENSE)** | Open-source MIT License. |

---

## 👥 Authors & Core Collaborators

Cortex OS is architected and built by:

| Collaborator | GitHub | Role |
| :--- | :--- | :--- |
| **Mridul Singhal** | [@singhalmridul](https://github.com/singhalmridul) | Architecture, Telemetry Ingestion, DataEngine & Privacy Filters |
| **Simran Agarwal** | [@officialsimranagarwal](https://github.com/officialsimranagarwal) | Product Design, UI/UX System, Cognitive Intelligence & Workflows |

---

## 📄 License

Cortex OS is open-source software licensed under the [MIT License](LICENSE).  
Copyright © 2026 Mridul Singhal, Simran Agarwal.
