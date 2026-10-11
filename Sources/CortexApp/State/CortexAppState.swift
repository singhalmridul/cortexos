import Foundation
import SwiftUI
import CortexCore
import AppKit

public struct EpisodeItem: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let appName: String
    public let timestamp: Date
    public let fileURL: URL
    public let actionCount: Int
    public let snippet: String
    public let thumbnailURL: URL?
}

@MainActor
public final class CortexAppState: ObservableObject {
    public static let shared = CortexAppState()
    
    @Published public var isObserving: Bool = true
    @Published public var lastSyncDate: Date? = nil
    @Published public var isSyncing: Bool = false
    @Published public var episodesTodayCount: Int = 0
    @Published public var actionsTodayCount: Int = 0
    @Published public var recentEpisodes: [EpisodeItem] = []
    @Published public var searchQuery: String = ""
    @Published public var isHUDVisible: Bool = false
    
    private let vaultURL: URL
    private let gitSync = GitSyncEngine.shared
    
    private init() {
        let config = CortexConfig.load()
        self.vaultURL = config.resolvedVaultURL
        refreshVaultData()
        
        // Listen to Git status changes
        gitSync.onStatusChanged = { [weak self] status in
            Task { @MainActor [weak self] in
                guard let self = self else { return }
                switch status {
                case .syncing:
                    self.isSyncing = true
                case .success(let date, _):
                    self.isSyncing = false
                    self.lastSyncDate = date
                    self.refreshVaultData()
                case .failed(_, _):
                    self.isSyncing = false
                default:
                    break
                }
            }
        }
        
        // Periodic refresh of vault statistics every 5 seconds
        Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshVaultData()
            }
        }
    }
    
    public var filteredEpisodes: [EpisodeItem] {
        if searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return recentEpisodes
        }
        let q = searchQuery.lowercased()
        return recentEpisodes.filter {
            $0.title.lowercased().contains(q) ||
            $0.appName.lowercased().contains(q) ||
            $0.snippet.lowercased().contains(q)
        }
    }
    
    public func triggerManualSync() {
        guard !isSyncing else { return }
        isSyncing = true
        Task {
            _ = await gitSync.syncNow()
            self.refreshVaultData()
        }
    }
    
    public func openVaultInFinder() {
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: vaultURL.path)
    }
    
    public func openVaultInObsidian() {
        let obsidianURL = URL(string: "obsidian://open?path=\(vaultURL.path.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")")
        if let url = obsidianURL, NSWorkspace.shared.open(url) {
            return
        }
        openVaultInFinder()
    }
    
    public func refreshVaultData() {
        let episodesDir = vaultURL.appendingPathComponent("episodes")
        guard FileManager.default.fileExists(atPath: episodesDir.path) else { return }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let todayString = dateFormatter.string(from: Date())
        let todayDir = episodesDir.appendingPathComponent(todayString)
        
        var items: [EpisodeItem] = []
        var totalActions = 0
        
        // Scan today's episodes
        if let files = try? FileManager.default.contentsOfDirectory(at: todayDir, includingPropertiesForKeys: [.contentModificationDateKey]) {
            self.episodesTodayCount = files.filter { $0.pathExtension == "md" }.count
            
            for file in files where file.pathExtension == "md" {
                if let content = try? String(contentsOf: file) {
                    let lines = content.components(separatedBy: .newlines)
                    let actions = lines.filter { $0.hasPrefix("### [") }.count
                    totalActions += actions
                    
                    let appName = extractMetadata(from: content, key: "application") ?? "System"
                    let windowTitle = extractMetadata(from: content, key: "window_title") ?? "Workflow"
                    let title = "\(appName) — \(windowTitle)"
                    
                    let snippet = lines.first(where: { $0.hasPrefix("- **Target**:") || $0.hasPrefix("- **Content") }) ?? "Active session"
                    
                    // Extract first thumbnail if available
                    var thumbURL: URL? = nil
                    if let imgLine = lines.first(where: { $0.contains("![") && $0.contains("assets/") }),
                       let range1 = imgLine.range(of: "("),
                       let range2 = imgLine.range(of: ")") {
                        let relativePath = String(imgLine[range1.upperBound..<range2.lowerBound])
                        thumbURL = vaultURL.appendingPathComponent(relativePath)
                    }
                    
                    let modDate = (try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
                    
                    items.append(EpisodeItem(
                        id: file.lastPathComponent,
                        title: title,
                        appName: appName,
                        timestamp: modDate,
                        fileURL: file,
                        actionCount: actions,
                        snippet: snippet.replacingOccurrences(of: "- **Target**: ", with: "")
                            .replacingOccurrences(of: "- **Content / Value**: ", with: ""),
                        thumbnailURL: thumbURL
                    ))
                }
            }
        }
        
        self.actionsTodayCount = totalActions
        self.recentEpisodes = items.sorted(by: { $0.timestamp > $1.timestamp })
    }
    
    private func extractMetadata(from content: String, key: String) -> String? {
        let pattern = "\(key): \"(.*)\""
        if let regex = try? NSRegularExpression(pattern: pattern),
           let match = regex.firstMatch(in: content, range: NSRange(content.startIndex..<content.endIndex, in: content)),
           let range = Range(match.range(at: 1), in: content) {
            return String(content[range])
        }
        return nil
    }
}
