import Foundation

public final class MarkdownVaultWriter: @unchecked Sendable {
    public let vaultURL: URL
    private let lock = NSLock()
    private var currentEpisode: ActionEpisode?
    private var currentEpisodeFileURL: URL?
    private var previousEpisode: ActionEpisode?
    private var previousEpisodeFileURL: URL?
    private var lastAction: ObservedAction?
    
    private let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()
    
    private let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()
    
    private let isoFormatter = ISO8601DateFormatter()
    
    public init(vaultPath: String? = nil) {
        if let path = vaultPath {
            self.vaultURL = URL(fileURLWithPath: path)
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
            self.vaultURL = home.appendingPathComponent("Documents/CortexVault", isDirectory: true)
        }
        setupVaultDirectories()
    }
    
    private func setupVaultDirectories() {
        let episodesURL = vaultURL.appendingPathComponent("episodes", isDirectory: true)
        let playbooksURL = vaultURL.appendingPathComponent("playbooks", isDirectory: true)
        let dailyURL = vaultURL.appendingPathComponent("daily_digests", isDirectory: true)
        let appsURL = vaultURL.appendingPathComponent("apps", isDirectory: true)
        
        try? FileManager.default.createDirectory(at: episodesURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: playbooksURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: dailyURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: appsURL, withIntermediateDirectories: true)
    }
    
    public func appendAction(_ action: ObservedAction) {
        lock.lock()
        defer { lock.unlock() }
        
        let now = Date()
        
        // Start a new episode if:
        // 1. None exists
        // 2. The active application changed
        // 3. Current episode has been idle > 5 minutes
        if currentEpisode == nil ||
            currentEpisode?.appName != action.appName ||
            now.timeIntervalSince(currentEpisode?.endTime ?? now) > 300 {
            startNewEpisodeLocked(for: action)
        }
        
        currentEpisode?.actions.append(action)
        currentEpisode?.endTime = now
        
        let stepNumber = currentEpisode?.actions.count ?? 1
        
        // Write/append action to file with causal why/after links
        writeActionToFileLocked(action, stepNumber: stepNumber)
        
        lastAction = action
    }
    
    private func startNewEpisodeLocked(for action: ObservedAction) {
        let now = Date()
        let dayString = dateFormatter.string(from: now)
        let dayDir = vaultURL.appendingPathComponent("episodes/\(dayString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: dayDir, withIntermediateDirectories: true)
        
        let safeHost = Host.current().localizedName?
            .replacingOccurrences(of: " ", with: "-")
            .replacingOccurrences(of: "'", with: "")
            .lowercased() ?? "mac"
        
        let timestamp = Int(now.timeIntervalSince1970)
        let newEpisodeId = "ep_\(safeHost)_\(timestamp)"
        
        // 1. Finalize previous episode if active
        if var finishedEpisode = currentEpisode, let oldFileURL = currentEpisodeFileURL {
            finishedEpisode.nextEpisodeId = newEpisodeId
            finalizeEpisodeLocked(finishedEpisode, at: oldFileURL, nextId: newEpisodeId, dayString: dayString)
            self.previousEpisode = finishedEpisode
            self.previousEpisodeFileURL = oldFileURL
        }
        
        // 2. Initialize new episode
        let episode = ActionEpisode(
            id: newEpisodeId,
            deviceId: safeHost,
            startTime: now,
            endTime: now,
            appName: action.appName,
            windowTitle: action.windowTitle,
            actions: [],
            previousEpisodeId: previousEpisode?.id,
            nextEpisodeId: nil
        )
        
        self.currentEpisode = episode
        let fileURL = dayDir.appendingPathComponent("\(newEpisodeId).md")
        self.currentEpisodeFileURL = fileURL
        
        let prevLink = previousEpisode != nil ? "[[\(previousEpisode!.id)]]" : "none"
        let prevNav = previousEpisode != nil ? "[[episodes/\(dayString)/\(previousEpisode!.id)|⬅ Previous Episode (\(previousEpisode!.appName))]]" : "*Beginning of Recording*"
        
        // 3. Write initial frontmatter with Obsidian wikilinks for Knowledge Graph
        let header = """
        ---
        episode_id: "\(episode.id)"
        device_id: "\(episode.deviceId)"
        start_time: "\(isoFormatter.string(from: episode.startTime))"
        application: "[[apps/\(episode.appName)|\(episode.appName)]]"
        window_title: "\(episode.windowTitle)"
        previous_episode: "\(prevLink)"
        next_episode: "in_progress"
        daily_digest: "[[daily_digests/\(dayString)|\(dayString)]]"
        ---

        # Episode: [[apps/\(episode.appName)|\(episode.appName)]] — \(episode.windowTitle)

        > 🗺️ **Navigation Wireframe**: \(prevNav) | [[daily_digests/\(dayString)|📅 Daily Timeline]] | [[apps/\(episode.appName)|🌐 Application Hub]]

        ## 📋 Interaction Narrative & Causal Chain

        """
        try? header.write(to: fileURL, atomically: true, encoding: .utf8)
        
        // Register in app hub and daily index
        updateAppHub(appName: episode.appName, episodeId: episode.id, dayString: dayString, windowTitle: episode.windowTitle)
        updateDailyDigest(dayString: dayString, episodeId: episode.id, appName: episode.appName, windowTitle: episode.windowTitle, startTime: episode.startTime)
    }
    
    private func finalizeEpisodeLocked(_ episode: ActionEpisode, at fileURL: URL, nextId: String, dayString: String) {
        // Generate Mermaid workflow diagram
        let mermaid = generateMermaidDiagram(for: episode)
        let playbookPath = compileTaskPlaybookLocked(episode, dayString: dayString)
        
        let footer = """


        ---

        ## 🗺️ Interaction Wireframe & Decision Graph

        ```mermaid
        \(mermaid)
        ```

        > 📖 **Synthesized Task Playbook**: [[\(playbookPath)|Task Decision Playbook ➔]]
        > 🔗 **Next Episode Link**: [[episodes/\(dayString)/\(nextId)|Next Episode ➡]]
        """
        
        if let fileHandle = try? FileHandle(forWritingTo: fileURL) {
            fileHandle.seekToEndOfFile()
            if let data = footer.data(using: .utf8) {
                fileHandle.write(data)
            }
            try? fileHandle.close()
        }
        
        // Update App Hub & Daily Digest with final action count
        updateAppHub(appName: episode.appName, episodeId: episode.id, dayString: dayString, windowTitle: episode.windowTitle, actionCount: episode.actions.count)
        updateDailyDigest(dayString: dayString, episodeId: episode.id, appName: episode.appName, windowTitle: episode.windowTitle, startTime: episode.startTime, actionCount: episode.actions.count)
    }
    
    // MARK: - Task Decision Playbook Compilation
    
    private func compileTaskPlaybookLocked(_ episode: ActionEpisode, dayString: String) -> String {
        let playbooksDayDir = vaultURL.appendingPathComponent("playbooks/\(dayString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: playbooksDayDir, withIntermediateDirectories: true)
        
        let playbookFilename = "playbook_\(episode.id).md"
        let playbookFileURL = playbooksDayDir.appendingPathComponent(playbookFilename)
        let relativePath = "playbooks/\(dayString)/playbook_\(episode.id)"
        
        // Analyze cognitive deliberations & friction
        let deliberateActions = episode.actions.filter { ($0.dwellDuration ?? 0) >= 5.0 }
        let revisedActions = episode.actions.filter { ($0.revisionCount ?? 0) > 0 }
        let frictionActions = episode.actions.filter { $0.frictionFlag != nil }
        
        var decisionsMarkdown = ""
        if deliberateActions.isEmpty && revisedActions.isEmpty {
            decisionsMarkdown = "- *Fluent execution: No prolonged hesitation or draft revisions detected.*\n"
        } else {
            for act in deliberateActions {
                let target = act.element.title ?? act.element.role
                let dwell = String(format: "%.1f", act.dwellDuration ?? 0)
                decisionsMarkdown += "- **Deliberation (\(dwell)s)** on `\(act.element.role)` \"\(target)\": Evaluated context before executing `\(act.eventType.rawValue)`.\n"
            }
            for act in revisedActions {
                let target = act.element.title ?? act.element.role
                decisionsMarkdown += "- **Revision (\(act.revisionCount!) backspaces)** on `\(act.element.role)` \"\(target)\": Draft reconsidered and rephrased before submission.\n"
            }
        }
        
        var frictionMarkdown = ""
        if frictionActions.isEmpty {
            frictionMarkdown = "- *No friction points detected (zero rage clicks or thrashing).*\n"
        } else {
            for act in frictionActions {
                frictionMarkdown += "- **\(act.frictionFlag!)**\n"
            }
        }
        
        // Compile cloneable agent action sequence
        var stepsMarkdown = ""
        for (idx, act) in episode.actions.enumerated() {
            let desc = synthesizeActionDescription(action: act)
            stepsMarkdown += "\(idx + 1). **[\(act.appName)]** \(desc)\n"
        }
        if stepsMarkdown.isEmpty {
            stepsMarkdown = "1. No actions recorded.\n"
        }
        
        let playbookContent = """
        ---
        playbook_id: "playbook_\(episode.id)"
        target_app: "[[apps/\(episode.appName)|\(episode.appName)]]"
        window: "\(episode.windowTitle)"
        date: "\(dayString)"
        episode: "[[episodes/\(dayString)/\(episode.id)|\(episode.id)]]"
        total_actions: \(episode.actions.count)
        deliberations_count: \(deliberateActions.count)
        revisions_count: \(revisedActions.count)
        frictions_count: \(frictionActions.count)
        ---

        # 📖 Task Decision Playbook: [[apps/\(episode.appName)|\(episode.appName)]] — \(episode.windowTitle)

        > **Executive Task Synthesis**: Reconstructed human decision-making and reproducible operational workflow compiled by Cortex OS.

        ## 🎯 Goal & Environmental Context
        - **Primary Application**: [[apps/\(episode.appName)|\(episode.appName)]]
        - **Active Window**: "\(episode.windowTitle)"
        - **Underlying Telemetry Trace**: [[episodes/\(dayString)/\(episode.id)|\(episode.id)]]

        ## 🧠 Key Decision Points & Cognitive Deliberations
        \(decisionsMarkdown)

        ## ⚠️ Behavioral Friction & Impediments
        \(frictionMarkdown)

        ## 🤖 Cloneable Agent Playbook (Reproducible Workflow)
        \(stepsMarkdown)
        """
        
        try? playbookContent.write(to: playbookFileURL, atomically: true, encoding: .utf8)
        return relativePath
    }
    
    private func writeActionToFileLocked(_ action: ObservedAction, stepNumber: Int) {
        guard let fileURL = currentEpisodeFileURL else { return }
        
        let timeStr = timeFormatter.string(from: action.timestamp)
        let anchor = "step-\(stepNumber)"
        
        // Synthesize Causal Context (Why) & Outcome (What Happened After)
        let whyContext = synthesizeWhyContext(action: action, previous: lastAction)
        let actionDescription = synthesizeActionDescription(action: action)
        let outcome = synthesizeOutcome(action: action)
        
        var actionMarkdown = "\n<a id=\"\(anchor)\"></a>\n"
        actionMarkdown += "### 📍 Step \(stepNumber): [\(timeStr)] \(action.eventType.rawValue.uppercased())\n"
        actionMarkdown += "- ⚡ **Action Performed**: \(actionDescription)\n"
        
        if let title = action.element.title, !title.isEmpty {
            actionMarkdown += "- 🎯 **Target Element**: `\(action.element.role)` \"\(title)\""
        } else {
            actionMarkdown += "- 🎯 **Target Element**: `\(action.element.role)`"
        }
        
        let coordX = Int(action.element.coordinates.x)
        let coordY = Int(action.element.coordinates.y)
        if coordX != 0 || coordY != 0 {
            actionMarkdown += " at coordinates `(\(coordX), \(coordY))`\n"
        } else {
            actionMarkdown += "\n"
        }
        
        actionMarkdown += "- 🧠 **Why / Preceding Context**: \(whyContext)\n"
        actionMarkdown += "- 🔄 **What Happened After**: \(outcome)\n"
        
        if let payload = action.payload, !payload.isEmpty {
            if action.eventType == .onScreenText {
                actionMarkdown += "- 📄 **Visible Screen Text**:\n```text\n\(payload)\n```\n"
            } else {
                actionMarkdown += "- 📦 **Content / Value**: `\(payload)`\n"
            }
        }
        
        if action.isRedacted {
            actionMarkdown += "- 🛡️ **Security**: *[Sanitized via Zero-Knowledge Filter]*\n"
        }
        
        if let dwell = action.dwellDuration, dwell >= 3.0 {
            let label = dwell >= 20.0 ? "Deep Deliberation / Cognitive Pause" : "Deliberation / Context Evaluation"
            actionMarkdown += "- ⏱️ **Cognitive Dwell**: `\(String(format: "%.1f", dwell))s` (*\(label)*)\n"
        }
        
        if let rev = action.revisionCount, rev > 0 {
            actionMarkdown += "- ✏️ **Revision / Reconsideration**: `\(rev)` characters backspaced/rephrased before committing.\n"
        }
        
        if let friction = action.frictionFlag {
            actionMarkdown += "- ⚠️ **Behavioral Friction**: **\(friction)**\n"
        }
        
        if let assetPath = action.visualAssetPath {
            actionMarkdown += "- 📸 **Visual Snapshot**: ![\(action.eventType.rawValue)](\(assetPath))\n"
        }
        
        // In-note step navigation
        if stepNumber > 1 {
            actionMarkdown += "- 🔗 **Flow Wireframe**: [[#step-\(stepNumber - 1)|⬅ Step \(stepNumber - 1)]] ➔ [[#step-\(stepNumber)|Current]]\n"
        } else {
            actionMarkdown += "- 🔗 **Flow Wireframe**: *Step 1 (Episode Entry Point)*\n"
        }
        
        if let fileHandle = try? FileHandle(forWritingTo: fileURL) {
            fileHandle.seekToEndOfFile()
            if let data = actionMarkdown.data(using: .utf8) {
                fileHandle.write(data)
            }
            try? fileHandle.close()
        }
    }
    
    // MARK: - Causal Narrative Synthesis
    
    private func synthesizeWhyContext(action: ObservedAction, previous: ObservedAction?) -> String {
        if let explicit = action.contextDescription {
            return explicit
        }
        guard let prev = previous else {
            return "Session inception: User initiated workflow within `\(action.appName)` (`\(action.windowTitle)`)."
        }
        
        switch prev.eventType {
        case .textInput:
            let input = prev.payload ?? "input"
            return "User finished typing `\"\(input)\"` in `\(prev.element.role)` and executed subsequent action."
        case .mouseClick:
            let title = prev.element.title ?? prev.element.role
            return "Continuation immediately following click on \"\(title)\"."
        case .screenContext:
            return "Window context or document switched to `\(prev.windowTitle)`; user responded to new screen state."
        case .onScreenText:
            let snippet = prev.payload?.prefix(50).replacingOccurrences(of: "\n", with: " ") ?? ""
            return "User observed visible screen content (\"\(snippet)...\") and performed follow-up interaction."
        case .clipboardCopy:
            return "User copied text to pasteboard and transitioned to target operation."
        case .audioTranscribed:
            return "Followed verbal instruction or audio stream: \"\(prev.payload ?? "")\"."
        case .fileDownloaded:
            return "User triggered by file landing in Downloads folder."
        default:
            return "Sequential step continuing from prior `\(prev.eventType.rawValue)` interaction."
        }
    }
    
    private func synthesizeActionDescription(action: ObservedAction) -> String {
        let title = action.element.title ?? action.element.role
        switch action.eventType {
        case .mouseClick:
            return "Left-clicked \"\(title)\"."
        case .mouseRightClick:
            return "Right-clicked \"\(title)\" to summon contextual action menu."
        case .mouseMiddleClick:
            return "Middle-clicked \"\(title)\" (e.g. background tab / link action)."
        case .mouseDrag:
            return "Performed mouse drag gesture on \"\(title)\"."
        case .mouseScroll:
            return "Scrolled view `\(action.payload ?? "")` to inspect content."
        case .textInput:
            return "Typed input `\"\(action.payload ?? "")\"` into `\(action.element.role)`."
        case .keyShortcut:
            return "Executed keyboard shortcut `\(action.payload ?? "")`."
        case .screenContext:
            return "Focused active window `\"\(action.windowTitle)\"`."
        case .onScreenText:
            return "Captured and parsed visible on-screen text."
        case .clipboardCopy:
            return "Copied content `\"\(action.payload ?? "")\"` to clipboard."
        case .fileDownloaded:
            return "Downloaded new file: `\(action.payload ?? "")`."
        case .audioTranscribed:
            return "Transcribed audio speech from `\(action.element.title ?? "microphone")`."
        case .accessoryChanged:
            return "Hardware configuration changed: `\(action.payload ?? "")`."
        case .systemPresence:
            return "macOS presence shift: `\(action.payload ?? "")`."
        default:
            return "Executed `\(action.eventType.rawValue)` on `\(title)`."
        }
    }
    
    private func synthesizeOutcome(action: ObservedAction) -> String {
        if let explicit = action.outcomeDescription {
            return explicit
        }
        switch action.eventType {
        case .mouseClick:
            return "Triggered element event; visual state captured; waiting for target interface reaction."
        case .mouseRightClick:
            return "Contextual menu revealed on screen."
        case .textInput:
            return "Value committed to field; buffer cleared."
        case .mouseScroll:
            return "Viewport offset shifted; new content brought into view."
        case .screenContext:
            return "System frontmost application and active focus updated."
        case .onScreenText:
            return "Extracted text indexed into searchable Second Brain memory."
        case .clipboardCopy:
            return "Data ready on pasteboard for paste operation in subsequent app."
        case .fileDownloaded:
            return "File persisted on filesystem; available for processing."
        default:
            return "Action committed to local episode audit stream."
        }
    }
    
    // MARK: - Mermaid Wireframe Flowchart
    
    private func generateMermaidDiagram(for episode: ActionEpisode) -> String {
        guard !episode.actions.isEmpty else {
            return "flowchart TD\n  Empty[\"No actions recorded\"]\n"
        }
        
        var lines: [String] = []
        lines.append("flowchart TD")
        lines.append("  classDef startNode fill:#1e1e2e,stroke:#89b4fa,stroke-width:2px,color:#cdd6f4;")
        lines.append("  classDef actionNode fill:#313244,stroke:#f9e2af,stroke-width:1.5px,color:#cdd6f4;")
        lines.append("  classDef resultNode fill:#181825,stroke:#a6e3a1,stroke-width:1px,color:#a6adc8;")
        
        let safeApp = episode.appName.replacingOccurrences(of: "\"", with: "'")
        lines.append("  Start([\"🚀 Entry: \(safeApp)\"]):::startNode")
        
        var prevNodeId = "Start"
        for (idx, action) in episode.actions.prefix(20).enumerated() {
            let stepNum = idx + 1
            let nodeId = "Step\(stepNum)"
            
            let safeTitle = (action.element.title ?? action.element.role)
                .replacingOccurrences(of: "\"", with: "'")
                .replacingOccurrences(of: "[", with: "(")
                .replacingOccurrences(of: "]", with: ")")
                .replacingOccurrences(of: "\n", with: " ")
            let truncatedTitle = safeTitle.count > 35 ? String(safeTitle.prefix(35)) + "..." : safeTitle
            
            let eventName = action.eventType.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
            let nodeLabel = "\(stepNum). \(eventName)<br/>'\(truncatedTitle)'"
            
            lines.append("  \(nodeId)[\"\(nodeLabel)\"]:::actionNode")
            lines.append("  \(prevNodeId) --> \(nodeId)")
            prevNodeId = nodeId
        }
        
        if episode.actions.count > 20 {
            lines.append("  More[\"... (\(episode.actions.count - 20) more actions)\"]:::resultNode")
            lines.append("  \(prevNodeId) --> More")
        }
        
        return lines.joined(separator: "\n")
    }
    
    // MARK: - Knowledge Hub Updaters
    
    private func updateAppHub(appName: String, episodeId: String, dayString: String, windowTitle: String, actionCount: Int = 1) {
        let safeName = appName.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let appFileURL = vaultURL.appendingPathComponent("apps/\(safeName).md")
        
        let episodeLink = "- [[episodes/\(dayString)/\(episodeId)|\(episodeId)]] — *\"\(windowTitle)\"* (\(actionCount) actions)"
        
        if FileManager.default.fileExists(atPath: appFileURL.path) {
            if let content = try? String(contentsOf: appFileURL, encoding: .utf8), !content.contains(episodeId) {
                if let fileHandle = try? FileHandle(forWritingTo: appFileURL) {
                    fileHandle.seekToEndOfFile()
                    if let data = "\n\(episodeLink)".data(using: .utf8) {
                        fileHandle.write(data)
                    }
                    try? fileHandle.close()
                }
            }
        } else {
            let initialContent = """
            ---
            application: "\(appName)"
            type: "application_hub"
            ---

            # 🌐 Application Hub: \(appName)

            > Hub connecting all recorded workflows and user interactions across macOS for `\(appName)`.

            ## 📋 Recorded Episodes
            \(episodeLink)
            """
            try? initialContent.write(to: appFileURL, atomically: true, encoding: .utf8)
        }
    }
    
    private func updateDailyDigest(dayString: String, episodeId: String, appName: String, windowTitle: String, startTime: Date, actionCount: Int = 1) {
        let dailyFileURL = vaultURL.appendingPathComponent("daily_digests/\(dayString).md")
        let timeStr = timeFormatter.string(from: startTime)
        let episodeEntry = "- [\(timeStr)] [[episodes/\(dayString)/\(episodeId)|\(episodeId)]] — [[apps/\(appName)|\(appName)]] — *\"\(windowTitle)\"* (\(actionCount) actions)"
        
        if FileManager.default.fileExists(atPath: dailyFileURL.path) {
            if let content = try? String(contentsOf: dailyFileURL, encoding: .utf8), !content.contains(episodeId) {
                if let fileHandle = try? FileHandle(forWritingTo: dailyFileURL) {
                    fileHandle.seekToEndOfFile()
                    if let data = "\n\(episodeEntry)".data(using: .utf8) {
                        fileHandle.write(data)
                    }
                    try? fileHandle.close()
                }
            }
        } else {
            let initialContent = """
            ---
            date: "\(dayString)"
            type: "daily_timeline_index"
            ---

            # 📅 Daily Workflow Timeline: \(dayString)

            > Master chronological timeline linking all interaction episodes recorded on this day.

            ## 🕒 Episodes
            \(episodeEntry)
            """
            try? initialContent.write(to: dailyFileURL, atomically: true, encoding: .utf8)
        }
    }
}
