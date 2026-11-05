# Cortex OS: Functional Knowledge & User Experience Specification

> **An in-depth functional manual detailing user-facing capabilities, mental state models, interaction workflows, and screen specifications in Cortex OS.**

---

## 🧭 Functional Overview

Cortex OS transforms how knowledge workers interact with their Macs by operating as an external **cognitive co-processor**. Rather than requiring manual note-taking or invasive surveillance, Cortex operates quietly in the background, continuously organizing human actions into structured memory.

---

## 🖥️ Screen-by-Screen Functional Specifications

```mermaid
flowchart TD
    APP["Cortex OS Application"]
    APP --> NOW["1. Now Dashboard\n(Live Mind State & Resume Point)"]
    APP --> REC["2. Total Recall\n(Natural Language Multimodal Search)"]
    APP --> TIME["3. Timeline\n(Time Machine Scrubber)"]
    APP --> AGENT["4. Automation Studio\n(Repetitive Loops & SOP Playbooks)"]
    APP --> MEET["5. Meetings\n(Local Transcription & Commitments)"]
    APP --> JOURN["6. Causal Journal\n(Trigger → Research → Fix Graph)"]
    APP --> INS["7. Insights Ledger\n(Focus Curves & Accomplishments)"]
    APP --> CAL["8. Calendar\n(Context-Aware Agenda & Reminders)"]
    APP --> PRIV["9. Privacy & Vault\n(Audit Redactions & Excluded Apps)"]
    APP --> SET["10. Settings\n(Sensor Toggles & Git Bindings)"]
    APP --> HUD["Spotlight Command HUD (⌘ + Shift + Space)"]
```

---

### 1. Now Dashboard (`NowDashboardView.swift`)
The operational cockpit of Cortex OS:
- **The Living Emoji (`LivingEmojiView`)**: A responsive cognitive face that dynamically adapts its gaze, expression, and ambient glow to reflect your live mental state (Deep Flow, Cognitive Saturation, Fatigue, Distraction).
- **Mind State Assessment**: Displays current work mode (e.g. *"Deep Flow · Xcode · notifications held"*), focus percentage (e.g. 86%), cognitive load score, and context switch rate.
- **"Where You Left Off" Resumption Card**: When returning to your Mac after an interruption, this card presents:
  1. **Focus**: The active file/project (e.g. `DataQueryAPI.swift`).
  2. **Status**: The state of the workspace (e.g. `1 failing test: testEmptyQueryClears`).
  3. **Next Step**: The unresolved intent (e.g. `Clear searchResults before the early return`).
  4. **Resume Workspace Button**: 1-click button that restores the exact windows, tabs, and terminal directory from before the break.
- **Commitments Checklist**: Shows open promises made during recent meetings, tagged by urgency and source meeting.
- **Daily Mind Spectrum Bar**: A color-coded timeline across the day showing hours spent in Flow, Deep Work, Meetings, Friction, and Idle time.

---

### 2. Total Recall (`TotalRecallView.swift` & `RecallAnswerSynthesizer.swift`)
Universal multi-modal search engine over everything you have seen, typed, heard, copied, or downloaded:
- **Natural Language Search Bar**: Ask questions the way you would ask a colleague:
  - *"Where did I put that tracking link from the 3 PM call?"*
  - *"What error did I hit in the audio resampler?"*
  - *"What was the first thing I worked on today?"*
  - *"What did Simran say about the onboarding wireframes?"*
- **Sub-50ms Synthesized Answers**: Automatically extracts the answer, highlights key URLs or code snippets, and cites the moments it came from.
- **Filter Chips**: Filter by modality:
  - `Screen`: Visual frame text recognized by Apple Vision OCR.
  - `Speech`: Transcriptions from microphone and meeting audio.
  - `Clipboard`: Copied text, links, and code snippets.
  - `Downloads`: Newly downloaded files with origins and sizes.
  - `Typed`: Semantic text input entered in editors and terminals.
- **Split-Screen Inspector**: Selecting any result opens a detailed card with visual crop thumbnails, application icon, exact timestamp, and 1-click copy/open actions.

---

### 3. Timeline Scrubber (`TimelineView.swift`)
A Time Machine for your workday:
- **Interactive Scrubber**: Drag through your day in 15-minute intervals.
- **Application Badges**: Color-coded segments indicating active tools (Xcode, Safari, Slack, Figma, Terminal).
- **Visual Thumbnail Feed**: See visual diff crops showing how documents, code files, and browsers evolved over the day.
- **Idle Gap Detection**: Automatically isolates true breaks and lunch periods from work sessions.

---

### 4. Automation Studio & Agents (`AutomationStudioView.swift` & `AutomationDetector.swift`)
Transforms repetitive mechanical workflows into validated autonomous agents:
- **Repetitive Loop Detection**: Scans sequential telemetry. When a user repeats a deterministic pattern $\ge 3\times$ (e.g., copying rows from Google Sheets into accounting software), an alert card surfaces:
  > *"You've moved invoice rows from Sheets into Xero 14 times today. Would you like me to auto-fill the remaining 12 rows?"*
- **SOP Playbook Generator**: Automatically drafts structured Standard Operating Procedures in Markdown with:
  - **Trigger**: Initiating event.
  - **Input**: Extracted parameters.
  - **Processing**: Field transformations and validation.
  - **Output**: Form submissions or API payloads.
- **Mermaid Workflow Visualizer**: Renders interactive diagrams displaying the decision tree.
- **Confidence-Gated Staging**:
  1. *Phase 1 (Shadow Mode)*: The agent predicts the next action in the background without executing; must achieve $\ge 98\%$ accuracy across 50 cases.
  2. *Phase 2 (Supervised Execution)*: Pre-fills forms and prompts for 1-click confirmation.
  3. *Phase 3 (Full Autonomy)*: Executes automatically with exception alerts.
- **ROI Savings Calculator**: Computes exact hours saved per month and monetary value based on your configured hourly rate.

---

### 5. Meetings Intelligence (`MeetingsView.swift`)
On-device call transcription and commitment extraction:
- **Local WhisperKit Speech-to-Text**: High-accuracy transcription running on Apple Neural Engine. Zero audio ever leaves your computer.
- **Talk vs. Listen Ratio**: Displays a balanced gauge showing your speaking duration versus active listening time.
- **Automated Commitments & Promises**: Identifies promises made during calls (e.g. *"I'll share the WhisperKit benchmarks with Marco by Friday"*) and automatically pins them to your action items.
- **Participant Analysis**: Tracks attendees across Zoom, Google Meet, Microsoft Teams, and Slack Huddles.

---

### 6. Causal Journal (`CausalJournalView.swift` & `CausalEventLinker.swift`)
An automated engineering and work journal:
- **Causal Chain Reconstruction**: Automatically links problem-solving workflows:
  $$\text{1. Trigger (Terminal Crash)} \longrightarrow \text{2. Research (Safari Lookups)} \longrightarrow \text{3. Fix (Code Edit \& Test Pass)}$$
- **Markdown Vault Integration**: Exports structured entries directly into your local Markdown vault with Obsidian-compatible `[[Wikilinks]]`.

---

### 7. Insights & Productivity Ledger (`ProductivityView.swift`)
Objective behavioral analytics for focus and well-being:
- **Focus Time vs. Fragmented Time**: Compares deep work hours against time lost to rapid context switching.
- **Context Switch Rate**: Tracks switches per hour (e.g., $\le 4/\text{hr}$ during deep flow vs. $> 50/\text{hr}$ during fragmented overload).
- **Burnout Warning System**: Flags late-night fatigue and elevated typing backspaces.
- **Shipped Accomplishments**: Quantifies high-impact deliverables completed throughout the week.

---

### 8. Calendar & Contextual Agenda (`CalendarView.swift`)
Connects historical memory with your upcoming schedule:
- **Interactive Daily Schedule**: Displays calendar slots merged with live meeting transcriptions and related todos.
- **Contextual Reminders**: Automatically reminds you of commitments made in previous 1:1 meetings before your next call with that person starts.

---

### 9. Privacy & Vault Governance (`PrivacyVaultView.swift`)
Full transparency and control over what is recorded:
- **Zero-Knowledge Status Card**: Live counter of total moments captured and secrets redacted today.
- **Application & Domain Blacklist**: Toggle buttons to permanently exclude 1Password, Bitwarden, Signal, Apple Keychain, or personal banking sites.
- **Live Regex Redaction Inspector**: View real-time previews of sanitized text streams (e.g., `export OPENAI_API_KEY=[REDACTED_API_KEY]`).
- **Markdown Vault Explorer**: Interactive tree explorer of local files in `~/Documents/CortexVault`.

---

### 10. The Spotlight-Style Command HUD (`CommandHUDView.swift`)
Summoned instantly from anywhere via **`⌘ + Shift + Space`**:
- A sleek, floating frosted-glass omnibar.
- Type any question or keyword to search across the entire day.
- Returns instant answers with snippet previews, exact timestamps, and direct jump buttons in $< 50\text{ ms}$.
- Supports quick actions: *"Pause observing for 1 hour"*, *"Sync vault now"*, *"Resume workspace"*.

