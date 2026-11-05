import Foundation
import CortexCore

/// Analyzes interaction velocity, keystroke revisions, and linguistic markers
/// to infer current mood, emotional state, and flow vs. frustration.
public struct MoodAnalyzer {
    
    public static func analyze(recentActions: [ObservedAction]) -> MoodAssessment {
        guard !recentActions.isEmpty else {
            return MoodAssessment(state: .calm, score: 0.7, contributingFactors: ["No recent activity"])
        }
        
        let now = Date()
        let windowDurationMinutes = max(1.0, now.timeIntervalSince(recentActions.first?.timestamp ?? now) / 60.0)
        
        // 1. Calculate Context Thrashing (App/Window switches per minute)
        // Check both explicit event types AND app-to-app transitions across sequential telemetry
        var appSwitches = recentActions.filter { $0.eventType == .appSwitched || $0.eventType == .windowFocused }.count
        var lastApp = ""
        for a in recentActions {
            let app = a.appName.lowercased()
            if !app.isEmpty && app != lastApp {
                if !lastApp.isEmpty {
                    appSwitches += 1
                }
                lastApp = app
            }
        }
        let thrashRate = Double(appSwitches) / windowDurationMinutes
        
        // 2. Calculate Typing Revision Rate (backspaces / revisions per minute)
        var totalRevisions = 0
        var totalFrictions = 0
        for a in recentActions {
            if let rev = a.revisionCount {
                totalRevisions += rev
            }
            if a.frictionFlag != nil {
                totalFrictions += 1
            }
        }
        let typoRevisionRate = Double(totalRevisions) / windowDurationMinutes
        
        // 3. Sentiment & Linguistic Cue Mining
        var frustrationScore = 0.0
        var hesitationScore = 0.0
        var flowScore = 0.0
        var factors: [String] = []
        
        let frustrationWords = ["error", "fail", "failed", "broken", "why", "stuck", "heck", "bug", "crash", "wrong", "issue", "problem"]
        let hesitationWords = ["maybe", "perhaps", "i think", "not sure", "guess", "might", "possibly", "could be"]
        let flowWords = ["fixed", "resolved", "pass", "passed", "works", "success", "complete", "great", "done"]
        
        for a in recentActions {
            guard let text = a.payload?.lowercased() else { continue }
            
            for word in frustrationWords where text.contains(word) {
                frustrationScore += 1.0
            }
            for word in hesitationWords where text.contains(word) {
                hesitationScore += 1.0
            }
            for word in flowWords where text.contains(word) {
                flowScore += 1.0
            }
        }
        
        // Active Application Context
        let activeApp = recentActions.last?.appName ?? "primary workspace"
        let recentActionsSlice = recentActions.filter { now.timeIntervalSince($0.timestamp) <= 300 } // last 5 minutes
        let isRecentlyActive = !recentActionsSlice.isEmpty
        
        // 4. Synthesize Mood State
        let state: MoodState
        let finalScore: Double
        
        if totalFrictions >= 3 || thrashRate >= 8.0 || frustrationScore >= 3.0 {
            state = .frustrated
            finalScore = 0.25
            if thrashRate >= 8.0 { factors.append("Rapid context switching (\(String(format: "%.1f", thrashRate)) apps/min)") }
            if totalFrictions > 0 { factors.append("High backspacing friction (\(totalRevisions) revisions)") }
            if frustrationScore > 0 { factors.append("Repeated error/debugging text cues") }
        } else if hesitationScore >= 3.0 || (typoRevisionRate >= 15.0 && thrashRate >= 4.0) {
            state = .hesitant
            finalScore = 0.45
            factors.append("Frequent sentence re-phrasing and hedging language")
        } else if thrashRate <= 2.5 && typoRevisionRate <= 5.0 && (windowDurationMinutes >= 4.0 || flowScore >= 1.0) {
            state = .flow
            finalScore = 0.90
            factors.append("Steady, uninterrupted focus in \(activeApp)")
            factors.append("Low error rate and smooth keystroke cadence")
        } else if flowScore >= 2.0 || (thrashRate <= 3.5 && isRecentlyActive) {
            state = .focused
            finalScore = 0.85
            factors.append("Purposeful forward progress in \(activeApp)")
        } else {
            state = .calm
            finalScore = 0.70
            factors.append("Balanced interaction pace in \(activeApp)")
        }
        
        let justification: String
        switch state {
        case .frustrated:
            justification = "Encountering debugging friction or repeated roadblocks in \(activeApp). High context switching (\(String(format: "%.1f", thrashRate)) apps/min) or repeated error cues were detected."
            
        case .hesitant:
            justification = "Deep in thought and deliberating next steps in \(activeApp). Interaction shows thoughtful pauses, query re-formulations, or revisions as you evaluate options."
            
        case .flow:
            justification = "You are in a wonderful flow state! Working with uninterrupted momentum in \(activeApp), making steady progress with smooth cadence and zero thrashing."
            
        case .focused:
            justification = "Laser focused with clear forward momentum in \(activeApp). Your attention is centered on your workspace with a steady, productive rhythm."
            
        case .calm:
            justification = "Your work pace in \(activeApp) is balanced and relaxed. Steady interaction cadence with healthy pauses and sustainable rhythm."
            
        case .fatigued:
            justification = "Natural fatigue setting in after an extended session. Your interaction pace is gently winding down—stepping away for a short break will help recharge."
            
        case .anxious:
            justification = "Paced multitasking detected with elevated window shifts. Interaction indicates rapid switching across competing priorities."
        }
        
        return MoodAssessment(
            state: state,
            score: finalScore,
            contextThrashingRate: thrashRate,
            typoRevisionRate: typoRevisionRate,
            contributingFactors: factors,
            summaryJustification: justification
        )
    }
}
