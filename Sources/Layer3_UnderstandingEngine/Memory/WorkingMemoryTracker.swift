import Foundation
import CortexCore

public enum WorkingMemoryTracker {
    
    private static let conceptKeywords = [
        "whisperkit", "screencapturekit", "sqlite", "fts5", "coreaudio", "eventtap",
        "swiftpm", "async/await", "binary search", "b-tree", "bloom filter", "wal mode",
        "neural engine", "tokenizers", "actors", "sendable"
    ]
    
    public static func track(actions: [ObservedAction]) -> WorkingMemoryAssessment {
        var files = Set<String>()
        var concepts = Set<String>()
        var entities = Set<String>()
        
        let fileExtensions = [".swift", ".py", ".ts", ".js", ".json", ".md", ".sh", ".c", ".cpp", ".rs"]
        
        for action in actions {
            let title = action.element.title ?? ""
            let payload = action.payload ?? ""
            let combined = "\(title) \(payload)"
            
            // Extract files from window titles or payload
            let tokens = combined.split(whereSeparator: { $0.isWhitespace || $0 == "—" || $0 == "-" || $0 == ":" })
            for token in tokens {
                let s = String(token).trimmingCharacters(in: .punctuationCharacters)
                for ext in fileExtensions {
                    if s.hasSuffix(ext) && s.count > ext.count {
                        files.insert(s)
                    }
                }
            }
            
            // Extract concepts
            let lower = combined.lowercased()
            for c in conceptKeywords {
                if lower.contains(c) {
                    concepts.insert(c.capitalized)
                }
            }
            
            // Extract apps as entities
            if !action.appName.isEmpty && action.appName != "loginwindow" {
                entities.insert(action.appName)
            }
        }
        
        let sortedFiles = Array(files).sorted()
        let sortedConcepts = Array(concepts).sorted()
        let sortedEntities = Array(entities).sorted()
        
        var summary = "Active context holds "
        if !sortedFiles.isEmpty {
            summary += "\(sortedFiles.count) file(s) [\(sortedFiles.prefix(3).joined(separator: ", "))]"
        }
        if !sortedConcepts.isEmpty {
            summary += " covering [\(sortedConcepts.prefix(3).joined(separator: ", "))]"
        }
        if sortedFiles.isEmpty && sortedConcepts.isEmpty {
            summary = "Working memory is clear or unspecialized."
        }
        
        return WorkingMemoryAssessment(
            activeConcepts: sortedConcepts,
            activeFiles: sortedFiles,
            activeEntities: sortedEntities,
            mentalModelSummary: summary
        )
    }
}
