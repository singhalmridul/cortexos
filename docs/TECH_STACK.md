# Cortex OS: Tech Stack & Engineering Inventory

> **An exhaustive breakdown of every framework, programming language, system API, local AI model, database engine, and communication protocol powering Cortex OS.**

---

## 🏗️ Architecture Overview

Cortex OS adheres to **Clean Architecture** and **Layered Domain-Driven Design (DDD)** principles:

```text
┌─────────────────────────────────────────────────────────────────┐
│                     Layer 4: Presentation                       │
│     SwiftUI • AppKit • Liquid Glass Materials • Living Emoji    │
└────────────────────────────────┬────────────────────────────────┘
                                 │
┌────────────────────────────────▼────────────────────────────────┐
│             Layer 3: Cognitive Understanding Engine             │
│    Focus • Load • Mood • Fatigue • Intent • Causal Linker       │
└────────────────────────────────┬────────────────────────────────┘
                                 │
┌────────────────────────────────▼────────────────────────────────┐
│                 Layer 2: Fast Retrieval Engine                  │
│    Temporal Ring Buffer (RAM) • SQLite WAL • FTS5 Full-Text     │
└────────────────────────────────┬────────────────────────────────┘
                                 │
┌────────────────────────────────▼────────────────────────────────┐
│                   Layer 1: Observer Daemon                      │
│    CGEventTap • AXUIElement • ScreenCaptureKit • WhisperKit     │
└────────────────────────────────┬────────────────────────────────┘
                                 │
┌────────────────────────────────▼────────────────────────────────┐
│                 Layer 0: CortexCore Foundation                  │
│   Zero-Knowledge Privacy • Markdown Vault • GitHub Sync Engine  │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🛠️ Complete Tech Stack Inventory

### 1. Languages & Compilers
| Technology | Version | Purpose |
| :--- | :--- | :--- |
| **Swift** | `5.10+` / `6.x` | Primary systems language; provides memory safety, strong static typing, and Swift Concurrency (`Sendable`, `async`/`await`). |
| **Zsh / Bash** | `5.x` | Service lifecycle scripts, LaunchDaemon installers, packaging, and system diagnostics (`doctor.sh`). |
| **Markdown** | CommonMark / GFM | Human-readable, sovereign storage format for all recorded action episodes and SOP playbooks. |
| **HTML5 / CSS3 / ES6** | Modern Web | Lightweight standalone companion web documentation and interactive preview canvas. |

---

### 2. Native macOS & Apple System Frameworks
| Framework / API | Role in Cortex OS | Performance Characteristics |
| :--- | :--- | :--- |
| **`CoreGraphics` (`CGEventTap`)** | Global click, double-click, drag, and keystroke capture. | Sub-millisecond event interception via Mach ports (`kCGHIDEventTap`). |
| **`ApplicationServices` (`AXUIElement`)** | Zero-CPU semantic accessibility inspection (control roles, titles, values, secure text flags). | Execution latency $< 0.2\text{ ms}$ per UI element. |
| **`ScreenCaptureKit`** | Non-blocking frame buffer sampling for custom web/canvas apps (Figma, WebGL). | GPU-accelerated frame diffing with zero UI freezing. |
| **`Vision` (`VNRecognizeTextRequest`)** | Local optical character recognition (OCR) of on-screen content. | On-device Neural Engine processing; no visual frames leave the machine. |
| **`AVFoundation` (`AVAudioEngine`)** | Microphone stream routing, buffer capture, Voice Activity Detection (VAD). | 16 kHz resampled PCM audio pipeline (`AudioResampler.swift`). |
| **`AppKit` (`NSWorkspace`, `NSVisualEffectView`)** | Window lifecycle management, system hotkey monitoring (`⌘+Shift+Space`), Liquid Glass HUD window. | Native Apple desktop window styling with blur materials. |
| **`ServiceManagement` (`SMAppService`)** | LaunchDaemon and LaunchAgent management for self-healing background execution. | System-level lifecycle auto-respawn via `launchd`. |
| **`Combine`** | Reactive state propagation between low-level telemetry streams and SwiftUI views. | Zero-overhead publishers and debounced event pipelines. |

---

### 3. On-Device Machine Learning & Perception
| Technology | Provider / Library | Purpose & Implementation |
| :--- | :--- | :--- |
| **WhisperKit** | Argmax (`argmaxinc/WhisperKit`) | High-speed, multilingual automatic speech recognition (ASR) running directly on the Apple Neural Engine (ANE). |
| **Apple Neural Engine (ANE)** | Apple Silicon CoreML | Accelerates tensor operations for local WhisperKit models with minimal battery drain. |
| **Local NER & Regex** | Apple `NaturalLanguage` | Local Named Entity Recognition and regex pattern matching to mask credit cards, SSNs, and tokens in real time. |

---

### 4. Data Storage, Indexing & Retrieval
| Technology | Engine | Purpose & Architecture |
| :--- | :--- | :--- |
| **Tier-1 In-Memory Ring Buffer** | `TemporalRingBuffer` (Swift) | High-velocity ring buffer holding the most recent 25,000 events in strict chronological order with $O(\log N)$ binary search queries ($< 50\text{ ns}$). |
| **Tier-2 Relational Database** | `SQLite 3.x` with WAL Mode | Long-term indexed storage using Write-Ahead Logging (`PRAGMA journal_mode=WAL`) and 250ms batched disk transactions. |
| **Full-Text Search Engine** | `SQLite FTS5` | BM25-ranked full-text indexing over active payloads, on-screen OCR text, window titles, and URLs ($< 2\text{ ms}$ search SLA). |
| **Append-Only Markdown Vault** | `MarkdownVaultWriter` | Conflict-free session episode generator with Obsidian-ready `[[Wikilinks]]` and YAML metadata. |
| **Git Synchronization Engine** | `GitSyncEngine` & REST Client | Non-blocking background sync client pushing Markdown commits to private GitHub vaults. |

---

### 5. UI / UX & Design System
| Technology | Component | Details |
| :--- | :--- | :--- |
| **SwiftUI** | Presentation Framework | Declarative, reactive UI rendering across all 10 application screens and menu bar companion. |
| **Liquid Glass Materials** | `NSVisualEffectView` | Frosted translucency (`.hudWindow`, `.ultraThinMaterial`) with sub-pixel 1px gradient borders. |
| **Living Emoji** | `LivingEmojiView` | Interactive SVG-rendered avatar dynamically breathing and changing expressions based on user cognitive state. |
| **Apple Fluid Springs** | Animation Physics | Interpolated `.spring(response: 0.32, dampingFraction: 0.82)` timing curves for natural Apple-grade UI animations. |
| **Typography System** | Apple San Francisco | `SF Pro Display` for headers, `SF Pro Rounded` for metrics, and `New York` serif for historical journal logs. |

---

### 6. Development, Packaging & Testing
| Tool | Configuration | Role |
| :--- | :--- | :--- |
| **Swift Package Manager (SPM)** | `Package.swift` | Single multi-target package manifest declaring targets, products, and dependencies. |
| **GitHub Actions** | `.github/workflows/ci.yml` | Continuous integration running automated test suites on Apple Silicon `macos-14` runners. |
| **XCTest** | `Tests/CortexCoreTests/` | 20 unit tests covering binary search ring buffers, SQLite FTS5 search, debouncing, and cognitive analyzers. |
| **Codesigning & Packaging** | `codesign`, `scripts/package.sh` | Ad-hoc and Developer ID signing with Mach-O section plist injection (`__info_plist`). |

