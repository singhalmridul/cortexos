import Foundation
import CortexCore

public enum FocusAnalyzer {
    
    private static let distractionKeywords = [
        "twitter", "x.com", "reddit", "youtube", "tiktok", "instagram", "facebook", "netflix", "hulu"
    ]
    
    private static let workKeywords = [
        "xcode", "antigravity", "cursor", "vscode", "terminal", "iterm", "sublime", "second brain", "github",
        "figma", "claude", "slack", "notion", "linear", "jira"
    ]
    
    public static func analyze(actions: [ObservedAction]) -> FocusAssessment {
        guard !actions.isEmpty else {
            return FocusAssessment(state: .deepFlow, focusScore: 0.9, contextSwitchCount: 0)
        }
        
        let screenEvents = actions.filter { $0.eventType == .screenContext }
        var switches = 0
        var lastApp = ""
        var workAppCount = 0
        var distractionAppCount = 0
        var distractionTrigger: String? = nil
        var priorWasWork = false
        var lastDistractionTime: Date? = nil
        
        for event in screenEvents {
            let app = event.appName.lowercased()
            let title = (event.element.title ?? "").lowercased()
            let payload = (event.payload ?? "").lowercased()
            let fullText = "\(app) \(title) \(payload)"
            
            if app != lastApp {
                switches += 1
                lastApp = app
            }
            
            let isDistraction = distractionKeywords.contains { fullText.contains($0) }
            let isWork = workKeywords.contains { fullText.contains($0) }
            
            if isDistraction {
                distractionAppCount += 1
                lastDistractionTime = event.timestamp
                if priorWasWork && distractionTrigger == nil {
                    distractionTrigger = "Switched to \(event.appName) while working in primary project"
                }
            } else if isWork {
                workAppCount += 1
                priorWasWork = true
            }
        }
        
        let total = Double(screenEvents.count)
        let distractionRatio = total > 0 ? Double(distractionAppCount) / total : 0.0
        let switchRatePerMinute = total > 0 ? Double(switches) / max(1.0, (actions.last?.timestamp.timeIntervalSince(actions.first?.timestamp ?? Date()) ?? 60.0) / 60.0) : 0.0
        
        // Recency decay check: Is the distraction ongoing or very recent (within 3 minutes)?
        let now = Date()
        let isDistractionActive: Bool
        if let lastDistraction = lastDistractionTime {
            let lastEventIsDistraction = distractionKeywords.contains {
                let app = (screenEvents.last?.appName ?? "").lowercased()
                let title = (screenEvents.last?.element.title ?? "").lowercased()
                let payload = (screenEvents.last?.payload ?? "").lowercased()
                return "\(app) \(title) \(payload)".contains($0)
            }
            isDistractionActive = lastEventIsDistraction || now.timeIntervalSince(lastDistraction) < 180.0
        } else {
            isDistractionActive = false
        }
        
        let state: FocusState
        let score: Double
        let summary: String
        
        if isDistractionActive && (distractionRatio > 0.35 || (distractionTrigger != nil && distractionAppCount >= 3)) {
            state = .rabbitHole
            score = max(0.1, 0.4 - distractionRatio)
            summary = "Rabbit-hole detected: Attention diverted away from primary task."
        } else if switchRatePerMinute > 6.0 || switches > 20 {
            state = .fragmented
            score = max(0.2, 0.6 - (switchRatePerMinute * 0.05))
            summary = "Fragmented attention: High context switching rate (\(String(format: "%.1f", switchRatePerMinute)) switches/min)."
        } else if workAppCount > 0 && (!isDistractionActive || distractionAppCount == 0) && switchRatePerMinute <= 3.0 {
            state = .deepFlow
            score = min(1.0, 0.85 + (Double(workAppCount) / max(1.0, total)) * 0.15)
            summary = distractionAppCount > 0 ? "Recovered focus: Seamlessly transitioned back to primary workspace." : "Deep flow: High focus continuity with zero off-task distractions."
        } else {
            state = .shallowWork
            score = 0.70
            summary = "Shallow work: Steady activity with routine multi-tasking."
        }
        
        return FocusAssessment(
            state: state,
            focusScore: score,
            contextSwitchCount: switches,
            rabbitHoleDetected: state == .rabbitHole,
            distractionTrigger: state == .rabbitHole ? distractionTrigger : nil,
            evaluationSummary: summary
        )
    }
}
