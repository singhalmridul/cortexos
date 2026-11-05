import Foundation
import CortexCore

public enum CognitiveLoadEstimator {
    
    private static let errorKeywords = [
        "error:", "fatal error", "exception", "failed", "build failure", "crash", "traceback", "syntaxerror"
    ]
    
    public static func evaluate(actions: [ObservedAction]) -> CognitiveLoadAssessment {
        guard !actions.isEmpty else {
            return CognitiveLoadAssessment(state: .optimal, loadScore: 0.2)
        }
        
        var errorCount = 0
        var scrollEvents = 0
        var keyboardEvents = 0
        var denseReadingEvents = 0
        
        for action in actions {
            let payload = (action.payload ?? "").lowercased()
            let title = (action.element.title ?? "").lowercased()
            let combined = "\(payload) \(title)"
            
            if errorKeywords.contains(where: { combined.contains($0) }) {
                errorCount += 1
            }
            
            if action.eventType == .mouseScroll {
                scrollEvents += 1
            } else if action.eventType == .textInput || action.eventType == .keyShortcut {
                keyboardEvents += 1
            } else if action.eventType == .onScreenText && payload.count > 400 {
                denseReadingEvents += 1
            }
        }
        
        // Oscillation ratio: high scrolling compared to active typing indicates searching or re-reading
        let reReadingRatio = keyboardEvents > 0 ? Double(scrollEvents) / Double(keyboardEvents) : Double(scrollEvents)
        let oscillationCount = scrollEvents / 2
        
        // Error friction score
        let errorScore = min(1.0, Double(errorCount) * 0.20)
        
        // Base load score
        var loadScore = 0.20 + (errorScore * 0.50)
        if reReadingRatio > 2.0 && scrollEvents >= 3 {
            loadScore += 0.20
        }
        if denseReadingEvents > 5 {
            loadScore += 0.15
        }
        loadScore = min(1.0, max(0.0, loadScore))
        
        let state: CognitiveLoadState
        let recommendation: String
        
        if loadScore >= 0.85 {
            state = .saturated
            recommendation = "Cognitive saturation: High error friction and re-reading. Step back or break problem into smaller units."
        } else if loadScore >= 0.65 {
            state = .heavy
            recommendation = "Heavy mental processing: Dense technical reading and debugging active."
        } else if loadScore >= 0.40 {
            state = .moderate
            recommendation = "Moderate cognitive activity: Actively synthesizing code and documentation."
        } else {
            state = .optimal
            recommendation = "Optimal cognitive balance: Low mental friction and steady progress."
        }
        
        return CognitiveLoadAssessment(
            state: state,
            loadScore: loadScore,
            reReadingOscillationCount: oscillationCount,
            errorFrictionScore: errorScore,
            recommendation: recommendation
        )
    }
}
