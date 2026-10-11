# Cortex OS: Observer Engine

A high-density, always-on macOS telemetry daemon that observes user interactions, sanitizes sensitive data on-device, and streams clean Markdown memory episodes to a local vault ready for GitHub synchronization.

---

## 🏗️ Architecture Components Built

1. **`CortexCore` (Core Library)**:
   - **`ObservedEvent.swift`**: Data models for mouse clicks, scrolls, typing bursts, and UI elements.
   - **`PrivacyFilter.swift`**: Zero-knowledge sanitization engine:
     - Automatically suppresses keystrokes on secure password fields (`AXIsSecureTextInput`).
     - Blacklists password managers (1Password, Bitwarden, Keychain).
     - Redacts credit cards, SSNs, and API keys via regex on-device before writing to disk.
   - **`SemanticDebouncer.swift`**:
     - Coalesces rapid typing into coherent text sentences (triggers on 1.2s pause or Enter/Tab).
     - Coalesces scroll bursts into single directional actions.
   - **`MarkdownVaultWriter.swift`**:
     - Manages atomic, append-only Markdown episodes (`~/Documents/CortexVault/episodes/YYYY-MM-DD/`).
     - Outputs clean YAML frontmatter and human-readable action logs.

2. **`CortexObserver` (Engine Daemon & CLI)**:
   - **`EventTapService.swift`**: Low-level `CGEventTap` listening to system-wide clicks, keystrokes, and scroll wheels without blocking user input.
   - **`AccessibilityInspector.swift`**: Uses macOS `AXUIElement` to query button titles, roles, and input states in sub-milliseconds with near-zero CPU overhead.
   - **`PermissionManager.swift`**: Verifies and requests macOS Accessibility privileges.

3. **Daemon & Installation Scripts**:
   - `scripts/run_dev.sh`: Quick-start interactive launcher for live testing.
   - `scripts/com.cortex.observer.plist`: Apple `LaunchDaemon` service configuration with `KeepAlive: true` and `RunAtLoad: true`.
   - `scripts/install_daemon.sh`: Installs the observer as an unkillable, background system service.
   - `scripts/uninstall_daemon.sh`: Cleanly removes the daemon and plist.

---

## 🚀 How to Run & Test

### Option 1: Interactive Dev Mode (Terminal Output)
To see events in real-time as you click and type:
```bash
./scripts/run_dev.sh
```
*(Ensure Accessibility permission is granted to your Terminal / IDE in **System Settings ➔ Privacy & Security ➔ Accessibility**).*

### Option 2: Install as Always-On System Background Daemon
To install Cortex Observer so it runs permanently in the background (even across reboots and even if the app UI is closed):
```bash
sudo ./scripts/install_daemon.sh
```

To view the live background log:
```bash
tail -f /var/log/cortex_observer.log
```

To inspect generated Markdown memory:
```bash
ls -la ~/Documents/CortexVault/episodes/
```
