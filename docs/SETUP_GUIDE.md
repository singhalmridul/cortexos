# Cortex OS: Zero-to-One Setup & Installation Guide

> **A comprehensive, step-by-step guide to installing, configuring, compiling, and running Cortex OS from scratch on any macOS machine.**

---

## 📋 Table of Contents
1. [System Prerequisites](#1-system-prerequisites)
2. [Step 1: Install Developer Tools](#2-step-1-install-developer-tools)
3. [Step 2: Clone the Repository](#3-step-2-clone-the-repository)
4. [Step 3: Resolve Dependencies & Build](#4-step-3-resolve-dependencies--build)
5. [Step 4: Configure macOS TCC System Permissions](#5-step-4-configure-macos-tcc-system-permissions)
6. [Step 5: Setup Configuration & Vault Storage](#6-step-5-setup-configuration--vault-storage)
7. [Step 6: Launch Cortex OS](#7-step-6-launch-cortex-os)
8. [Step 7: Run System Diagnostics & Tests](#8-step-7-run-system-diagnostics--tests)
9. [Enterprise Fleet Deployment (MDM)](#9-enterprise-fleet-deployment-mdm)
10. [Troubleshooting & FAQ](#10-troubleshooting--faq)

---

## 1. System Prerequisites

| Component | Minimum Requirement | Recommended |
| :--- | :--- | :--- |
| **Operating System** | macOS 14.0 (Sonoma) | macOS 14.5+ or macOS 15.0+ (Sequoia) |
| **Processor** | Apple Silicon (M1 or later) or Intel Core i7/i9 | Apple Silicon (M1 Pro / M2 / M3 / M4) for local Neural Engine audio acceleration |
| **RAM** | 8 GB Unified Memory | 16 GB+ Unified Memory |
| **Disk Space** | 2 GB free disk space | 10 GB free space (for audio models & local vault) |
| **Swift Toolchain** | Swift 5.10+ | Swift 5.10+ (included in Xcode 15.3+) |

---

## 2. Step 1: Install Developer Tools

Before compiling Swift packages, ensure Xcode Command Line Tools are installed:

```bash
# 1. Install Command Line Tools
xcode-select --install

# 2. Verify Swift compiler installation
swift --version
# Expected output: Apple Swift version 5.10 (or newer)

# 3. Verify Git installation
git --version
# Expected output: git version 2.39.0 (or newer)
```

*(Optional)* If you use Homebrew:
```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

---

## 3. Step 2: Clone the Repository

Clone the Cortex OS repository to your local workspace:

```bash
# Clone via SSH (recommended)
git clone git@github.com:singhalmridul/cortexos.git "$HOME/Workspace/cortexos"

# Or clone via HTTPS
git clone https://github.com/singhalmridul/cortexos.git "$HOME/Workspace/cortexos"

# Enter the repository directory
cd "$HOME/Workspace/cortexos"
```

---

## 4. Step 3: Resolve Dependencies & Build

Cortex OS utilizes Swift Package Manager (SPM). All external dependencies (including Argmax WhisperKit) are resolved automatically:

```bash
# 1. Resolve Swift Package dependencies
swift package resolve

# 2. Build the full project (Release mode for maximum performance)
swift build -c release

# 3. Build for Debug (faster compilation for local hacking)
swift build
```

This compiles:
- `Layer1_ObserverEngine.dylib`
- `Layer2_DataEngine.dylib`
- `Layer3_UnderstandingEngine.dylib`
- `CortexCore.dylib`
- `ObserverEngine` (Background Daemon Executable)
- `CortexApp` (Desktop Application Executable)

---

## 5. Step 4: Configure macOS TCC System Permissions

To observe micro-interactions, transcribe speech, and inspect accessibility trees, macOS Transparency, Consent, and Control (TCC) permissions must be authorized.

### Required Permissions Table

| Permission | Purpose | Where to Enable in macOS System Settings |
| :--- | :--- | :--- |
| **Accessibility** | Inspect UI element labels, roles, and values (`AXUIElement`) in $< 0.2\text{ms}$. | `System Settings` $\rightarrow$ `Privacy & Security` $\rightarrow$ `Accessibility` |
| **Input Monitoring** | Capture clicks, scrolls, and semantic keystroke bursts (`CGEventTap`). | `System Settings` $\rightarrow$ `Privacy & Security` $\rightarrow$ `Input Monitoring` |
| **Screen Recording** | Visual frame diffs and Apple Vision OCR fallback for custom canvases. | `System Settings` $\rightarrow$ `Privacy & Security` $\rightarrow$ `Screen Recording` |
| **Microphone** | Local Whisper speech-to-text transcription for meeting dynamics. | `System Settings` $\rightarrow$ `Privacy & Security` $\rightarrow$ `Microphone` |

### Authorizing via Terminal
When running `CortexApp` or `ObserverEngine` for the first time, macOS will automatically display permission prompts. If you need to re-prompt or check status:

```bash
# Open Privacy & Security settings directly
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
```

Add your Terminal app (or `Cortex.app`) to the allowed list.

---

## 6. Step 5: Setup Configuration & Vault Storage

Cortex OS creates an append-only Markdown vault that works out-of-the-box with **Obsidian**.

### 1. Create Local Vault Directory
By default, Cortex writes to `~/Documents/CortexVault`:
```bash
mkdir -p "$HOME/Documents/CortexVault"
```

### 2. Configure Settings File (`.cortex_config.json`)
Copy the template configuration file:
```bash
cp .cortex_config.example.json .cortex_config.json
```

Edit `.cortex_config.json`:
```json
{
  "github_token": "YOUR_GITHUB_PERSONAL_ACCESS_TOKEN",
  "repo_owner": "YOUR_GITHUB_USERNAME",
  "repo_name": "cortex-memory-vault",
  "branch": "main",
  "sync_interval_seconds": 300,
  "vault_path": "~/Documents/CortexVault",
  "auto_create_repo_if_missing": true,
  "audio_locale": "auto"
}
```

> [!NOTE]
> `.cortex_config.json` is protected and ignored by `.gitignore`. Your personal tokens will never be committed to Git.
> If you do not wish to sync to GitHub, leave `github_token` blank; Cortex will operate purely in offline local-only mode.

### 3. (Optional) Open in Obsidian
1. Open the [Obsidian](https://obsidian.md) app on your Mac.
2. Click **"Open folder as vault"**.
3. Select `~/Documents/CortexVault`.
4. All daily digests, action episodes, and extracted playbooks will appear with live graph connections!

---

## 7. Step 6: Launch Cortex OS

Choose your preferred execution mode:

### Mode A: Native Desktop Application (Recommended)
Launches the full Apple Liquid Glass UI with Living Emoji, Productivity Ledger, and Automation Studio:
```bash
./scripts/run_app.sh
```
*(Or via Swift CLI: `swift run CortexApp`)*

### Mode B: Interactive Terminal Dev Mode
Runs the sensor daemon in your terminal with live real-time event streaming and audio transcription:
```bash
./scripts/run_dev.sh
```

### Mode C: Background LaunchAgent / LaunchDaemon Service
Installs Cortex as an unkillable background system service that starts automatically upon Mac login:
```bash
# Install and start background service
./scripts/install_service.sh

# Check live service status
./scripts/cortex_service.sh status

# Inspect real-time daemon logs
./scripts/cortex_service.sh logs

# Stop or restart service
./scripts/cortex_service.sh stop
./scripts/cortex_service.sh start
```

---

## 8. Step 7: Run System Diagnostics & Tests

### Automated Test Suite
Run the 20 unit tests to verify database migrations, binary search ring buffers, and cognitive analyzers:
```bash
swift test
```
All tests should pass in $\approx 0.03\text{ seconds}$:
```text
Test Suite 'CortexCoreTests.xctest' passed at 2026-11-05 16:03:21.531.
	 Executed 20 tests, with 0 failures (0 unexpected) in 0.030 seconds
```

### Automated Setup Doctor
Run the diagnostic script to verify your system setup:
```bash
./scripts/doctor.sh
```

---

## 9. Enterprise Fleet Deployment (MDM)

For enterprise administrators deploying Cortex OS across multiple Mac workstations:

### Silent TCC Pre-Authorization via Jamf / Kandji / Intune
Deploy an Apple Configuration Profile (`.mobileconfig`) containing:
1. **Accessibility Payload (`com.apple.TCC.configuration-profile-policy`)**:
   - `Allowed`: `true`
   - `CodeRequirement`: Set to the code signature of `com.cortex.app` or `com.cortex.observer`.
2. **ServiceManagement Daemon**:
   - Pre-approve the background daemon without requiring user confirmation via `SMAppService`.

---

## 10. Troubleshooting & FAQ

### Q1: `CGEventTapCreate returned NULL`
- **Cause**: Input Monitoring permission has not been authorized.
- **Fix**: Open `System Settings` $\rightarrow$ `Privacy & Security` $\rightarrow$ `Input Monitoring`, remove and re-add your terminal or Cortex app.

### Q2: WhisperKit takes time on the first launch
- **Cause**: On initial startup, WhisperKit downloads the local model weights into `~/Library/Caches/argmaxinc/WhisperKit` and compiles them for your Apple Silicon Neural Engine.
- **Fix**: Allow 30–60 seconds on the first run; subsequent starts are instant.

### Q3: How do I completely uninstall the background service?
```bash
./scripts/uninstall_service.sh
```

### Q4: How do I reset all permissions for testing?
```bash
tccutil reset Accessibility com.cortex.app
tccutil reset ListenEvent com.cortex.app
tccutil reset ScreenCapture com.cortex.app
```

