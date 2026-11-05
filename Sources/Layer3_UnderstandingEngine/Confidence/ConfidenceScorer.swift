import Foundation
import CortexCore

/// Measures topic-specific confidence, fluency, hesitation ratio, and documentation lookups
/// to build an evolving mastery profile of the user across domains.
public struct ConfidenceScorer {
    
    public static func evaluate(actions: [ObservedAction]) -> [TopicConfidence] {
        // Group actions by detected topic / domain
        var topicBuckets: [String: [ObservedAction]] = [:]
        
        for a in actions {
            let topic = extractTopic(from: a)
            topicBuckets[topic, default: []].append(a)
        }
        
        var confidences: [TopicConfidence] = []
        
        let hedgingWords = ["maybe", "perhaps", "i think", "not sure", "guess", "probably", "is that right"]
        
        for (topic, topicActions) in topicBuckets {
            guard topicActions.count >= 2 else { continue }
            
            var totalChars = 0
            var totalRevisions = 0
            var hedgingCount = 0
            var docLookups = 0
            
            for a in topicActions {
                let text = (a.payload ?? "").lowercased()
                totalChars += text.count
                if let rev = a.revisionCount {
                    totalRevisions += rev
                }
                
                for hedge in hedgingWords where text.contains(hedge) {
                    hedgingCount += 1
                }
                
                // Documentation lookups (StackOverflow, Apple Developer, Docs, GitHub Issues)
                if a.appName.contains("Chrome") || a.appName.contains("Safari") {
                    let win = a.windowTitle.lowercased()
                    if win.contains("docs") || win.contains("developer.apple") || win.contains("stackoverflow") || win.contains("github.com/argmaxinc") {
                        docLookups += 1
                    }
                }
            }
            
            // Calculate hesitation ratio (0.0 = completely fluent, 1.0 = heavy struggle)
            let rawHesitation = totalChars > 0 ? Double(totalRevisions) / Double(totalChars) : 0.0
            let normalizedHesitation = min(1.0, rawHesitation * 5.0 + Double(hedgingCount) * 0.2)
            
            // Confidence Score (1.0 - hesitation - doc lookup penalty)
            var score = 1.0 - (normalizedHesitation * 0.6) - (min(3.0, Double(docLookups)) * 0.1)
            score = max(0.1, min(1.0, score))
            
            let summary: String
            if score >= 0.80 {
                summary = "High fluency and decisive execution with low revision rate."
            } else if score >= 0.55 {
                summary = "Moderate confidence; steady progress with occasional reference lookups."
            } else {
                summary = "High hesitation detected. Frequent re-drafting and conceptual documentation searches."
            }
            
            confidences.append(
                TopicConfidence(
                    topic: topic,
                    confidenceScore: score,
                    hesitationRatio: normalizedHesitation,
                    documentationLookupCount: docLookups,
                    evaluationSummary: summary
                )
            )
        }
        
        return confidences.sorted(by: { $0.confidenceScore > $1.confidenceScore })
    }
    
    private static func extractTopic(from action: ObservedAction) -> String {
        let win = action.windowTitle
        
        if win.contains("AudioObserver") || win.contains("Whisper") || win.contains("ScreenCaptureKit") {
            return "Audio Architecture (WhisperKit & ScreenCaptureKit)"
        } else if win.contains("DataEngine") || win.contains("SQLite") || win.contains("FTS5") {
            return "Storage & Indexing Engine"
        } else if win.contains("Package.swift") || win.contains("Terminal") || win.contains("zsh") {
            return "Build Systems & Swift Package Manager"
        } else if !action.appName.isEmpty && action.appName != "System" {
            return action.appName
        }
        
        return "General Task"
    }
}
