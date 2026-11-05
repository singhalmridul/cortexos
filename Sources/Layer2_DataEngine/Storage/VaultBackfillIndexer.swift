import Foundation
import CortexCore

/// Backfills and indexes existing historical Markdown episodes from the Vault into Layer 2 SQLite & FTS5.
/// Fully idempotent (uses INSERT OR IGNORE) so existing records are preserved and never duplicated.
public struct VaultBackfillIndexer {
    
    public static func backfill(vaultURL: URL? = nil, into engine: DataEngine = .shared) -> Int {
        let rootURL: URL
        if let v = vaultURL {
            rootURL = v
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
            rootURL = home.appendingPathComponent("Documents/CortexVault/episodes", isDirectory: true)
        }
        
        guard FileManager.default.fileExists(atPath: rootURL.path) else { return 0 }
        
        var totalIndexed = 0
        let enumerator = FileManager.default.enumerator(at: rootURL, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
        
        var batch: [ObservedAction] = []
        let isoFormatter = ISO8601DateFormatter()
        
        while let fileURL = enumerator?.nextObject() as? URL {
            guard fileURL.pathExtension == "md" else { continue }
            guard let content = try? String(contentsOf: fileURL, encoding: .utf8) else { continue }
            
            let parsedActions = parseEpisodeContent(content, fileURL: fileURL, isoFormatter: isoFormatter)
            batch.append(contentsOf: parsedActions)
            
            if batch.count >= 200 {
                engine.eventStorage.insertBatch(batch)
                totalIndexed += batch.count
                batch.removeAll(keepingCapacity: true)
            }
        }
        
        if !batch.isEmpty {
            engine.eventStorage.insertBatch(batch)
            totalIndexed += batch.count
        }
        
        return totalIndexed
    }
    
    private static func parseEpisodeContent(_ content: String, fileURL: URL, isoFormatter: ISO8601DateFormatter) -> [ObservedAction] {
        var actions: [ObservedAction] = []
        
        // Extract frontmatter
        var defaultApp = "System"
        var defaultWindow = "Unknown Window"
        var baseDate = Date()
        
        let lines = content.components(separatedBy: .newlines)
        var inFrontmatter = false
        var fmEndLine = 0
        
        for (idx, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed == "---" {
                if !inFrontmatter {
                    inFrontmatter = true
                } else {
                    inFrontmatter = false
                    fmEndLine = idx
                    break
                }
            } else if inFrontmatter {
                if trimmed.hasPrefix("start_time:") {
                    let rawDate = trimmed.replacingOccurrences(of: "start_time:", with: "").trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
                    if let d = isoFormatter.date(from: rawDate) {
                        baseDate = d
                    }
                } else if trimmed.hasPrefix("application:") {
                    let rawApp = trimmed.replacingOccurrences(of: "application:", with: "")
                        .replacingOccurrences(of: "[[apps/", with: "")
                        .replacingOccurrences(of: "|", with: "")
                        .replacingOccurrences(of: "]]", with: "")
                        .trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
                    defaultApp = rawApp.components(separatedBy: " ").first ?? rawApp
                } else if trimmed.hasPrefix("window_title:") {
                    defaultWindow = trimmed.replacingOccurrences(of: "window_title:", with: "")
                        .trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
                }
            }
        }
        
        // Parse step sections
        let stepRegex = try? NSRegularExpression(pattern: #"### 📍 Step (\d+): \[([0-9:]+)\] ([A-Z_]+)"#)
        let bodyLines = lines[fmEndLine...]
        let fullBody = bodyLines.joined(separator: "\n")
        
        guard let regex = stepRegex else { return actions }
        let matches = regex.matches(in: fullBody, range: NSRange(fullBody.startIndex..., in: fullBody))
        
        let nsBody = fullBody as NSString
        let totalLen = nsBody.length
        
        for i in 0..<matches.count {
            let match = matches[i]
            guard let timeRange = Range(match.range(at: 2), in: fullBody),
                  let typeRange = Range(match.range(at: 3), in: fullBody) else { continue }
            
            let timeStr = String(fullBody[timeRange])
            let typeStr = String(fullBody[typeRange]).lowercased()
            
            // Extract block text between this step and the next
            let blockStart = match.range.location
            let nextLoc = (i + 1 < matches.count) ? matches[i + 1].range.location : totalLen
            let safeEnd = min(totalLen, max(blockStart, nextLoc))
            let safeLen = safeEnd - blockStart
            let blockContent = nsBody.substring(with: NSRange(location: blockStart, length: safeLen))
            
            // Extract payload / content
            var payload: String? = nil
            if let payloadRange = blockContent.range(of: "Content / Value**: `") {
                let rest = blockContent[payloadRange.upperBound...]
                if let endQuote = rest.range(of: "`") {
                    payload = String(rest[..<endQuote.lowerBound])
                }
            } else if let ocrRange = blockContent.range(of: "```text\n") {
                let rest = blockContent[ocrRange.upperBound...]
                if let endCode = rest.range(of: "\n```") {
                    payload = String(rest[..<endCode.lowerBound])
                }
            }
            
            // Parse event type
            let eventType: EventType
            switch typeStr {
            case "audio_transcribed": eventType = .audioTranscribed
            case "on_screen_text": eventType = .onScreenText
            case "screen_context": eventType = .screenContext
            case "text_input": eventType = .textInput
            case "mouse_click": eventType = .mouseClick
            case "clipboard_copy": eventType = .clipboardCopy
            case "system_presence": eventType = .systemPresence
            case "file_downloaded": eventType = .fileDownloaded
            case "accessory_changed": eventType = .accessoryChanged
            default: eventType = .screenContext
            }
            
            // Derive approximate step timestamp
            var actionDate = baseDate
            let parts = timeStr.components(separatedBy: ":")
            if parts.count == 3, let h = Int(parts[0]), let m = Int(parts[1]), let s = Int(parts[2]) {
                var cal = Calendar.current
                cal.timeZone = TimeZone.current
                if let adjusted = cal.date(bySettingHour: h, minute: m, second: s, of: baseDate) {
                    actionDate = adjusted
                }
            }
            
            // Generate deterministic UUID based on file and step
            let seed = "\(fileURL.lastPathComponent)_\(i)_\(timeStr)"
            let deterministicId = UUID(uuidString: deterministicUUIDString(seed)) ?? UUID()
            
            let action = ObservedAction(
                id: deterministicId,
                timestamp: actionDate,
                eventType: eventType,
                appName: defaultApp,
                windowTitle: defaultWindow,
                element: UIElementMetadata(role: typeStr, title: defaultApp),
                payload: payload,
                visualAssetPath: nil
            )
            actions.append(action)
        }
        
        return actions
    }
    
    private static func deterministicUUIDString(_ seed: String) -> String {
        var hash = UInt64(5381)
        for byte in seed.utf8 {
            hash = 127 * (hash & 0x00ffffffffffffff) + UInt64(byte)
        }
        let hex = String(format: "%016llx%016llx", hash, hash ^ 0xa5a5a5a5a5a5a5a5)
        let formatted = "\(hex.prefix(8))-\(hex.dropFirst(8).prefix(4))-\(hex.dropFirst(12).prefix(4))-\(hex.dropFirst(16).prefix(4))-\(hex.dropFirst(20).prefix(12))"
        return formatted
    }
}
