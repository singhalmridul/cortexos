import Foundation
import CortexCore

public enum IndecisionDetector {
    
    private static let criticalButtons = [
        "merge", "deploy", "submit", "publish", "send", "delete", "discard", "confirm"
    ]
    
    public static func detect(actions: [ObservedAction]) -> IndecisionAssessment {
        guard !actions.isEmpty else {
            return IndecisionAssessment(state: .decisive, hesitationScore: 0.1)
        }
        
        var appHistory: [String] = []
        var keystrokeCount = 0
        var lingeringButton: String? = nil
        
        for action in actions {
            if action.eventType == .screenContext {
                let app = action.appName
                if appHistory.last != app {
                    appHistory.append(app)
                }
            } else if action.eventType == .textInput || action.eventType == .keyShortcut {
                keystrokeCount += 1
            }
            
            // Check lingering over critical elements
            let title = (action.element.title ?? "").lowercased()
            let role = action.element.role.lowercased()
            if role.contains("button") || role.contains("menuitem") {
                for btn in criticalButtons {
                    if title.contains(btn) {
                        lingeringButton = action.element.title
                    }
                }
            }
        }
        
        // Detect Ping-Pong oscillation: e.g. [A, B, A, B, A, B]
        var pingPongCount = 0
        if appHistory.count >= 4 {
            for i in 3..<appHistory.count {
                if appHistory[i] == appHistory[i-2] && appHistory[i-1] == appHistory[i-3] && appHistory[i] != appHistory[i-1] {
                    pingPongCount += 1
                }
            }
        }
        
        let state: IndecisionState
        let score: Double
        let nudge: String?
        
        if pingPongCount >= 3 && keystrokeCount < 5 {
            state = .paralyzed
            score = 0.90
            nudge = "Decision paralysis: Toggling back and forth between two contexts without edits. Would you like a trade-off summary?"
        } else if pingPongCount >= 2 || (lingeringButton != nil && keystrokeCount == 0) {
            state = .hesitating
            score = 0.65
            let target = lingeringButton != nil ? " around '\(lingeringButton!)'" : ""
            nudge = "Hesitation detected\(target). Unsure of the next step? Consider verifying test output first."
        } else if appHistory.count > 5 && keystrokeCount < 10 {
            state = .exploring
            score = 0.35
            nudge = nil
        } else {
            state = .decisive
            score = 0.10
            nudge = nil
        }
        
        return IndecisionAssessment(
            state: state,
            hesitationScore: score,
            contextPingPongCount: pingPongCount,
            lingeringElement: lingeringButton,
            decisionNudge: nudge
        )
    }
}
