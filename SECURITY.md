# Security & Zero-Knowledge Privacy Policy

Cortex OS is built from the ground up on the principle of **Zero-Knowledge Privacy**. We consider telemetry protection, secret sanitization, and data sovereignty foundational requirements.

---

## 🛡️ The Zero-Knowledge Privacy Guarantee

1. **On-Device Interception & Sanitization**:
   - All input streams (keystrokes, clipboard, screen OCR, meeting audio) pass through a 3-stage local sanitization engine **before** touching SQLite or Markdown storage.
   - Secure input fields (`AXIsSecureTextInput == true`) drop all keyboard recording in hardware memory buffers.
   - Passwords managers (1Password, Bitwarden, Apple Keychain Access, KeePassXC) and blacklisted domains immediately pause the observer daemon.
   - PII, API keys (`sk-`, `ghp_`, `AKIA`), credit card numbers, and authorization headers are regex-scrubbed and replaced with `[REDACTED_...]` placeholders.

2. **Data Sovereignty**:
   - No telemetry, logs, audio, or OCR frames are transmitted to proprietary cloud backends.
   - Your memory vault is saved as plain, readable Markdown files on your local drive and only synchronized to a **private GitHub repository** that you own and authenticate with your personal credentials.

3. **Local AI & Perception**:
   - Audio transcription uses local **WhisperKit** running on the Apple Silicon Neural Engine (ANE).
   - On-screen text recognition uses Apple's native on-device **Vision Framework**.

---

## 🚨 Reporting a Vulnerability

If you discover a security vulnerability or a privacy leak bypass (e.g. an unmasked credential pattern or sandbox escape):

1. **Do not open a public GitHub issue.**
2. Email details, reproduction steps, and proof-of-concept logs to:
   **`security@mridulsinghal.com`** (or through GitHub's [Private Vulnerability Reporting](https://github.com/singhalmridul/cortexos/security/advisories/new)).
3. Include:
   - Operating system version (e.g. macOS 14.5 / macOS 15.0)
   - Cortex OS version or git commit hash
   - Description of the bypass or leakage vector
   - Sample unredacted output or reproduction script

### Response Timeline
- **Initial Response**: Within 24 hours.
- **Triage & Patch Estimate**: Within 72 hours.
- **Coordinated Disclosure**: Fix released via git patch and release tag.

