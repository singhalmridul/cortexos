import Foundation

public final class MarkdownVaultWriter: @unchecked Sendable {
    public let vaultURL: URL
    private let lock = NSLock()
    private var currentEpisode: ActionEpisode?
    private var currentEpisodeFileURL: URL?
    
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
        
        try? FileManager.default.createDirectory(at: episodesURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: playbooksURL, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: dailyURL, withIntermediateDirectories: true)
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
        
        // Write/append action to file
        writeActionToFileLocked(action)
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
        let episodeId = "ep_\(safeHost)_\(timestamp)"
        
        let episode = ActionEpisode(
            id: episodeId,
            deviceId: safeHost,
            startTime: now,
            endTime: now,
            appName: action.appName,
            windowTitle: action.windowTitle,
            actions: []
        )
        
        self.currentEpisode = episode
        let fileURL = dayDir.appendingPathComponent("\(episodeId).md")
        self.currentEpisodeFileURL = fileURL
        
        // Write initial frontmatter
        let header = """
        ---
        episode_id: "\(episode.id)"
        device_id: "\(episode.deviceId)"
        start_time: "\(isoFormatter.string(from: episode.startTime))"
        application: "\(episode.appName)"
        window_title: "\(episode.windowTitle)"
        ---

        # Episode: \(episode.appName) — \(episode.windowTitle)

        """
        try? header.write(to: fileURL, atomically: true, encoding: .utf8)
    }
    
    private func writeActionToFileLocked(_ action: ObservedAction) {
        guard let fileURL = currentEpisodeFileURL else { return }
        
        let timeStr = timeFormatter.string(from: action.timestamp)
        var actionMarkdown = "\n### [\(timeStr)] \(action.eventType.rawValue.uppercased())\n"
        
        if let title = action.element.title, !title.isEmpty {
            actionMarkdown += "- **Target**: `\(action.element.role)` \"\(title)\"\n"
        } else {
            actionMarkdown += "- **Target**: `\(action.element.role)`\n"
        }
        
        let coordX = Int(action.element.coordinates.x)
        let coordY = Int(action.element.coordinates.y)
        if coordX != 0 || coordY != 0 {
            actionMarkdown += "- **Coordinates**: `(\(coordX), \(coordY))`\n"
        }
        
        if let payload = action.payload, !payload.isEmpty {
            actionMarkdown += "- **Content / Value**: `\(payload)`\n"
        }
        
        if action.isRedacted {
            actionMarkdown += "- **Security**: *[Sanitized via Zero-Knowledge Filter]*\n"
        }
        
        if let assetPath = action.visualAssetPath {
            actionMarkdown += "- **Visual Snapshot**: ![\(action.eventType.rawValue)](\(assetPath))\n"
        }
        
        if let fileHandle = try? FileHandle(forWritingTo: fileURL) {
            fileHandle.seekToEndOfFile()
            if let data = actionMarkdown.data(using: .utf8) {
                fileHandle.write(data)
            }
            try? fileHandle.close()
        }
    }
}
