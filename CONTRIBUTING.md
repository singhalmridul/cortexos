# Contributing to Cortex OS

Thank you for your interest in contributing to Cortex OS! Cortex OS is a native macOS cognitive second brain, telemetry platform, and personal operating system.

---

## 🛠️ Development Setup

### Prerequisites
- macOS 14.0 (Sonoma) or macOS 15.0 (Sequoia) or later
- Apple Silicon Mac (M1/M2/M3/M4 recommended for local WhisperKit Neural Engine acceleration)
- Xcode 15.3+ or Swift 5.10+ command-line tools
- Git 2.x

### Clone & Build
```bash
git clone git@github.com:singhalmridul/cortexos.git
cd cortexos

# Build all packages
swift build

# Run full automated test suite (20 unit tests)
swift test
```

---

## 🚀 Running During Development

- **Launch macOS Desktop App (SwiftUI + AppKit)**:
  ```bash
  ./scripts/run_app.sh
  ```
- **Terminal Dev Mode (Live Whisper transcription & event stream)**:
  ```bash
  ./scripts/run_dev.sh
  ```
- **Launch Background Daemon Service**:
  ```bash
  ./scripts/install_service.sh
  ./scripts/cortex_service.sh status
  ./scripts/cortex_service.sh logs
  ```

---

## 📐 Codebase Architecture & Guidelines

Before submitting changes, review [ARCHITECTURE.md](ARCHITECTURE.md) to understand the layered design:

1. **`CortexCore`**: Foundation models, debouncers, Markdown vault writers, and the `PrivacyFilter`.
   - *Rule*: Never introduce code that bypasses `PrivacyFilter.shared.sanitizeText(...)`.
2. **`Layer1_ObserverEngine`**: Sensor daemon (`CGEventTap`, `AXUIElement`, `ScreenCaptureKit`, `AudioObserver`).
   - *Rule*: Keep accessibility tree queries lightweight ($< 0.2\text{ms}$). Use `VisualFrameObserver` only when `AXUIElement` exposes no semantic tree.
3. **`Layer2_DataEngine`**: Fast indexing (`TemporalRingBuffer` in RAM, SQLite WAL, FTS5).
   - *Rule*: All disk commits must be batched (default: 250ms or 50 items) to prevent disk I/O thrashing.
4. **`Layer3_UnderstandingEngine`**: State inference (`FocusAnalyzer`, `MoodAnalyzer`, `FatigueDetector`, `IntentSynthesizer`, `CausalEventLinker`).
   - *Rule*: Keep inference algorithms deterministic, testable, and free of heavy runtime dependencies.
5. **`CortexApp`**: Apple Liquid Glass UI (SwiftUI + AppKit).
   - *Rule*: Adhere strictly to the Apple Human Interface Guidelines and Liquid Glass theme (`CortexTheme.swift`, `VisualEffectView`).

---

## 🧪 Testing Checklist

All contributions must pass the test suite:
```bash
swift test
```
If you add new cognitive metrics, search strategies, or privacy redactions, add corresponding unit tests in:
- `Tests/CortexCoreTests/CortexCoreTests.swift`
- `Tests/CortexCoreTests/DataEngineTests.swift`
- `Tests/CortexCoreTests/UnderstandingEngineTests.swift`

---

## 🔀 Pull Request Process

1. Fork the repo and create your branch from `main`:
   ```bash
   git checkout -b feat/your-feature-name
   ```
2. Write clean, readable Swift code with clear commit messages following Conventional Commits (`feat:`, `fix:`, `perf:`, `docs:`, `test:`).
3. Ensure all tests pass.
4. Submit a Pull Request targeting `main`.

