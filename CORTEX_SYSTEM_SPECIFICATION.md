# Cortex OS: System Architecture & Specification Document

> **A native macOS Cognitive Cortex that continuously observes user interactions, compiles human decisions into structured Markdown memory on GitHub, clones workflows into autonomous agents, and predicts operational KPIs.**

---

## 1. System Overview & Core Pillars

Cortex OS is built upon six foundational pillars:
1. **The Unkillable Observer (Always-On Daemon)**: A resilient, persistent macOS system service capturing granular clicks, keystrokes, scrolls, and accessibility hierarchies.
2. **Zero-Knowledge Privacy & Auto-Redaction**: A local, on-device sanitization engine that prevents passwords, credit cards, PII, and private credentials from ever being recorded.
3. **Hybrid Storage & Conflict-Free Git Vault**: Lightweight text and Markdown synced to GitHub; media crops and visual diffs streamed to encrypted object storage (Git LFS / S3 / R2).
4. **The Active Copilot (Employee Superpower)**: Proactive workflow automation, repetitive task detection, and instant context resumption.
5. **The Agent Cloning & Staging Pipeline**: Shadow-mode observation, intent extraction into Markdown SOPs, and confidence-gated graduation to full autonomy.
6. **Predictive KPI & Behavioral Analytics Engine**: Transforming real-time micro-interactions into leading indicators for deal closing, operational bottlenecks, and burnout.

```mermaid
flowchart TD
    subgraph SYSTEM["1. macOS System & Fleet Layer"]
        A["User Input (Clicks, Keys, Scroll)"] --> B["Cortex Daemon (Always-On LaunchDaemon)"]
        MDM["Apple MDM (Jamf/Kandji .mobileconfig)"] -.->|Pre-authorizes| B
        B --> C["AXUIElement (Accessibility Tree)"]
        B --> D["ScreenCaptureKit (Visual Diffs)"]
    end

    subgraph PRIVACY["2. On-Device Sanitization Engine"]
        B & C & D --> REDACT["Local Privacy & Redaction Filter\n- AXIsSecureTextInput Masking\n- PII & Token Regex Scrubber\n- App / URL Blacklist"]
    end

    subgraph STORAGE["3. Hybrid Storage & Vault"]
        REDACT -->|Clean Text & Markdown| GIT[("GitHub Private Repository\n(Immutable Session Logs & SOPs)")]
        REDACT -->|Visual Crop Diff Assets| S3[("Encrypted Media Store\n(Git LFS / Cloudflare R2 / S3)")]
    end

    subgraph COPILOT["4. Native Apple UI & Active Copilot"]
        REDACT --> HUD["Spotlight-style HUD & Copilot\n(⌘ + Shift + Space)"]
        HUD --> REPEAT["Repetitive Task Autocomplete\n& Morning Context Resumption"]
    end

    subgraph AGENT["5. Agent Cloning & Staging"]
        GIT --> SHADOW["Shadow Mode Evaluation"]
        SHADOW -->|Confidence > 98%| EXEC["Autonomous Agent\n(Playwright / Computer Use / APIs)"]
    end

    subgraph PREDICT["6. Predictive Analytics"]
        GIT --> KPI["Predictive KPI Engine\n(Sales, Bottlenecks, Burnout)"]
    end
```

---

## 2. Installation, Daemon Lifecycle & Enterprise Fleet Deployment

### 2.1 The Hard Dependency Requirement
* The Cortex UI Application **cannot function without the Observer Daemon**.
* The installation wizard is a **gated prerequisite**: Setup halts immediately if the user declines to install or enable the background daemon.
* The Observer runs independently of the user interface. Closing or force-quitting the main UI app leaves the Observer recording in the background.

### 2.2 macOS Service Architecture
```text
/Library/LaunchDaemons/com.cortex.observer.plist  <-- Privileged background daemon
/Applications/Cortex.app                         <-- Main SwiftUI interface
/Library/PrivilegedHelperTools/com.cortex.helper <-- Self-healing helper tool
```
* **Service Configuration**:
  * Utilizes `SMAppService.daemon` (macOS 13+) or `/Library/LaunchDaemons` configured with:
    ```xml
    <key>KeepAlive</key>
    <true/>
    <key>RunAtLoad</key>
    <true/>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>AbandonProcessGroup</key>
    <true/>
    ```
  * `launchd` automatically relaunches the process in sub-second time if terminated.

### 2.3 Enterprise Fleet Deployment via Apple MDM
For multi-employee enterprise deployments:
* **Apple Configuration Profiles (`.mobileconfig`)**: IT administrators deploy configuration payloads via **Jamf, Kandji, or Microsoft Intune** to pre-grant permissions silently:
  * `Accessibility` payload (`com.apple.TCC.configuration-profile-policy`).
  * `System Extensions` and `Service Management` background execution rights.
* **Tamper Detection & Heartbeat**: If an employee disables permissions, unloads the daemon, or interferes with Git sync, Cortex broadcasts an immediate webhook heartbeat alert to the enterprise management console.

### 2.4 Standalone Onboarding Permission Gate
For manual installations, a 3-step permission gate enforces:
1. **Accessibility (`AXIsProcessTrustedWithOptions`)**: For reading UI controls, text, and hierarchies.
2. **Input Monitoring (`CGEventTap`)**: For global clicks, scrolls, and key combinations.
3. **Screen Recording (`CGPreflightScreenCaptureAccess`)**: For visual state diffs.

---

## 3. Zero-Knowledge Privacy & Auto-Redaction Engine

To ensure compliance (GDPR, SOC2, HIPAA) and protect credentials, **no unsanitized data ever touches disk or GitHub**.

### 3.1 Three-Stage On-Device Sanitization

```mermaid
flowchart LR
    RAW["Raw Input Event"] --> STAGE1["Stage 1: Secure Field Check\n(AXIsSecureTextInput == true)"]
    STAGE1 -->|If Secure| DROP["Drop Keystrokes\nLog: [Password Input Obfuscated]"]
    STAGE1 -->|If Regular| STAGE2["Stage 2: App & URL Blacklist\n(1Password, Banking, Medical)"]
    STAGE2 -->|If Blacklisted| PAUSE["Pause Observer Entirely"]
    STAGE2 -->|If Safe| STAGE3["Stage 3: Regex & PII Scrubber\nMask SSN, Credit Cards, API Keys"]
    STAGE3 --> CLEAN["Clean Sanitized Event"]
```

1. **Stage 1: Native Secure Field Interception**:
   * Inspects `AXUIElement` for the `AXIsSecureTextInput` attribute.
   * If `true`, all keyboard logging is disabled; the action is logged as `[Secure Input Focused]`.
2. **Stage 2: App & Domain Blacklisting**:
   * **Excluded Applications**: 1Password, Bitwarden, Apple Keychain Access, Signal, WhatsApp (configurable by admin).
   * **Excluded URLs**: Configurable regex matching personal banking, payroll portals, or personal email domains.
3. **Stage 3: PII & Token Scrubber**:
   * Scans text buffers using regex patterns and local Named Entity Recognition (NER) for:
     * Credit Card Numbers (`\b(?:\d{4}[ -]?){3}\d{4}\b`).
     * API Tokens & Private Keys (`ghp_[a-zA-Z0-9]{36}`, `sk_live_[a-zA-Z0-9]+`, AWS keys).
     * Passwords / Bearer tokens in URLs.
   * Replaces matches with `[REDACTED_API_KEY]`, `[REDACTED_PII]`.

---

## 4. Observer Engine: High-Density Event Capture

### 4.1 Event Ingestion
Triggers on every state transition via `CGEventTap`:
* **Mouse Clicks**: Down, Up, Double-click, Right-click with screen coordinates `(x, y)`.
* **Scrolls**: Directional wheel velocity and distance coalesced over 500ms windows.
* **Keystrokes**: Typing buffer coalesced until focus changes, `Enter`/`Tab` is pressed, or idle > 1.2s.
* **Window Lifecycle**: Focus change, window move, app activation (`NSWorkspace.didActivateApplicationNotification`).

### 4.2 Zero-CPU Inspection
* **Accessibility Tree First**: Reads button labels, element roles, and values directly from `AXUIElement` in < 0.2ms with near-zero CPU usage.
* **Visual Diff Fallback**: `ScreenCaptureKit` captures cropped bounding boxes only when an element is non-standard (e.g. custom canvas in Figma, WebGL, custom charting).

---

## 5. Hybrid Storage Architecture & Conflict-Free Git Sync

To prevent Git repository bloat (which happens when saving images directly in Git), Cortex uses a **Hybrid Media Strategy**:

```text
cortex-vault/
├── .cortex/
│   ├── config.json               # Sync settings, excluded apps, tokens
│   └── state.lock                # Local buffer lock file
├── episodes/                     # Immutable, append-only interaction sessions
│   └── 2026-10-11/
│       ├── ep_macbook01_09-15-20.md
│       └── ep_macbook01_10-02-14.md
├── playbooks/                    # Extracted SOPs & decision templates
│   └── customer_support/
│       └── refund_exceptions.md
├── daily_digests/                # Human-readable daily work logs
│   └── 2026-10-11.md
└── analytics/                    # Daily behavioral metrics & KPI signals
    └── 2026-10-11_metrics.json
```

### 5.1 Text in Git, Visuals in Object Storage
* **Markdown Logs**: All action logs, structured JSON metadata, and SOP playbooks are stored as text in Git.
* **Media Assets (Images/Crops)**: Visual state crops are compressed to `.webp` (80% smaller than PNG) and uploaded to an encrypted bucket (**Cloudflare R2 / AWS S3 / Git LFS**).
* **Embedded URLs**: The Markdown files reference the visual crops via signed CDN URLs:
  ```markdown
  - **Action**: Clicked `[Confirm Refund]`
  - **State Visual**: ![Crop](https://assets.cortex.internal/crops/20261011/crop_9482.webp)
  ```

### 5.2 Conflict-Free, Offline-Resilient Sync
* **Append-Only File Strategy**: Devices never edit the same log file. Each session creates a unique file tagged with the device ID and timestamp (`ep_<deviceID>_<timestamp>.md`). Merge conflicts are mathematically eliminated.
* **Offline Spooling**: When disconnected from the internet, actions spool locally in SQLite and Markdown. When connectivity resumes, the daemon commits and pushes the entire backlog in a single batched operation.

---

## 6. The Active Copilot: Turning Tracking into an Employee Superpower

Cortex is an **active assistant** that empowers the employee:

### 6.1 Repetitive Task Autocomplete
* **Detection Engine**: When an employee performs a repetitive loop 3 or more times (e.g., copying row from Excel $\rightarrow$ pasting into internal ERP $\rightarrow$ clicking Save), Cortex detects the deterministic pattern.
* **HUD Micro-Prompt**: A glassmorphic banner appears:
  > *"I noticed you're processing invoice rows. Would you like me to auto-fill the remaining 12 rows?"*
* **1-Click Execution**: The employee clicks `[Auto-Fill]`, and Cortex executes the rest in seconds.

### 6.2 Morning Context Resumption
* When returning to their Mac after an absence, the Spotlight HUD greets the employee:
  > *"Good morning, Alex. Here is where you left off on Friday:*
  > *• 2 draft emails to Acme Corp awaiting review.*
  > *• PR #142 in Xcode had 1 failing unit test.*
  > *• Click here to restore your Friday workspace tabs."*

---

## 7. The Agent Cloning & Confidence-Gated Staging Pipeline

How observed human behavior becomes a reliable, autonomous worker:

```mermaid
flowchart TD
    A["Raw Action Episodes in Git"] --> B["Intent Decompiler (LLM)"]
    B --> C["Standard Operating Procedure (SOP in Markdown)"]
    C --> D["Candidate Agent (Playwright / API / Computer Use)"]
    
    subgraph STAGING["Confidence-Gated Staging Layer"]
        D --> E["Phase 1: Shadow Mode\n(Agent predicts next action alongside human;\nDoes NOT execute live)"]
        E --> F{"Accuracy Threshold\nMatch Rate > 98%\nover 50 cases?"}
        F -->|No| G["Refine SOP & Prompting"]
        G --> E
        F -->|Yes| H["Phase 2: Human-in-the-Loop\n(Agent presents 1-click approval drafts)"]
        H --> I["Phase 3: Full Autonomy\n(Autonomous execution with exception alerts)"]
    end
```

### 7.1 Staging Progression
1. **Phase 1: Shadow Evaluation**:
   * The candidate agent runs in the background. As the human resolves tickets, the agent logs what it *would* have done.
   * If human and agent agree on actions and values, the confidence score increments.
2. **Phase 2: Supervised Execution**:
   * The agent prepares the full task (pre-fills form, drafts response) and prompts the human for a 1-click confirmation.
3. **Phase 3: Full Autonomy**:
   * Once confidence exceeds 98% across 50 consecutive scenarios, the agent is granted full autonomous access for that specific workflow.

---

## 8. Predictive KPI & Behavioral Analytics Engine

Cortex turns real-time micro-interactions into **Leading Business Indicators**:

| Business Domain | Observed Micro-Behaviors | Predicted KPI / Outcome |
| :--- | :--- | :--- |
| **Sales & Revenue** | Prospect research time prior to outreach, response latency to prospect emails, custom slide modifications. | **Deal Close Probability (%) & Revenue Slippage Risk.** |
| **Employee Well-being** | Excessive window switching (> 50/hr), typing error/backspace spikes, prolonged after-hours activity. | **Burnout Risk Index & Cognitive Friction Warning.** |
| **Operational Delivery**| Increased duration on order processing screens, repeated lookups in unintegrated tools. | **Backlog Spike Forecast & Delivery Delay Probability.** |
| **Internal Tooling ROI** | Frequent copy-paste cycles between internal tools, repetitive manual data re-entry. | **System Inefficiency ROI (Hours & Dollars lost per week).** |

---

## 9. Apple-Inspired UI / UX Design System

* **Form Factor**: Menu Bar Companion + Spotlight Floating HUD (`⌘ + Shift + Space`) + Time Machine Scrubber.
* **Visual Language**:
  * **Materials**: Liquid Glass `NSVisualEffectView` with `.hudWindow` and `.ultraThinMaterial`.
  * **Lighting & Borders**: 1px subtle iridescent borders (`LinearGradient` with soft violet/blue accents).
  * **Typography**: San Francisco Pro (`SF Pro Display` for headers, `SF Pro Rounded` for metrics, `New York` serif for memory entries).
  * **Animation Physics**: Native Apple fluid springs (`.spring(response: 0.32, dampingFraction: 0.82)`).
* **Interactive Elements**:
  1. **The Cortex Pulse (Menu Bar)**: A minimal living waveform indicating observation, auto-redaction status, and sync.
  2. **The Command HUD**: Floating pill-shaped input for asking natural language questions: *"Where did I put the tracking link from 3 PM?"*
  3. **The Time Machine Scrubber**: A horizontal scrubber showing the day's timeline with app badges, idle segments, and visual crop thumbnails.

---

## 10. Technical Stack

* **Operating System**: macOS 14.0+ (Sonoma, Sequoia).
* **Language & Frameworks**: Swift 5.10+ / SwiftUI / AppKit.
* **Observer APIs**: `CGEventTap`, `AXUIElement`, `ScreenCaptureKit`, `NSWorkspace`.
* **Daemon Management**: `SMAppService`, `launchd`.
* **Privacy Engine**: Apple `NaturalLanguage` framework (Local NER) + Swift Regex.
* **Storage & Sync**: Git 2.x / `LibGit2`, AWS S3 / Cloudflare R2 SDK.
* **AI & Intelligence**: Apple MLX / CoreML (Local Embeddings & Perception) + Cloud LLM APIs (Reasoning, SOP Synthesis, Agent Execution).

---

## 11. Implementation Milestones

- [ ] **Milestone 1: The Observer Daemon, Gated Installer & MDM Support**
  - Implement the `LaunchDaemon` service with self-healing restart.
  - Create the 3-step permission gating window (Accessibility, Input Monitoring, Screen Recording).
  - Add `.mobileconfig` MDM configuration template.
- [ ] **Milestone 2: Privacy Filter & High-Density Event Engine**
  - Integrate `AXIsSecureTextInput` detection and PII/Regex masking.
  - Hook `CGEventTap` for clicks, keys, and scrolls.
  - Implement semantic debouncing (typing and scroll coalescing).
- [ ] **Milestone 3: Hybrid Storage & Conflict-Free Git Sync**
  - Implement immutable, append-only Markdown episode writer.
  - Integrate WebP image compression and object storage upload for visual crops.
  - Build non-blocking background Git sync with offline spooling.
- [ ] **Milestone 4: Premium Apple-Inspired UI & Active Copilot**
  - Menu Bar status widget with live pulse animation.
  - Floating HUD (`⌘ + Shift + Space`) with frosted glass styling.
  - Timeline scrubber interface and repetitive task autocomplete prompt.
- [ ] **Milestone 5: The Agent Staging Pipeline & Predictive Analytics**
  - Build the Shadow-Mode evaluation engine and accuracy scorer.
  - Implement SOP extraction from action episodes.
  - Generate daily behavioral metrics and predictive KPI reports.
