import Foundation
import CortexCore

/// Monitors continuous screen session duration, circadian late-night time,
/// cognitive dwell slowdown, and respiratory acoustic strain to detect physical & mental fatigue.
public struct FatigueDetector {
    
    public static func evaluate(actions: [ObservedAction]) -> HealthAssessment {
        guard let first = actions.first, let last = actions.last else {
            return HealthAssessment(
                fatigueLevel: .fresh,
                continuousSessionMinutes: 0.0,
                isLateNightWork: isCurrentlyLateNight(),
                recommendation: "Ready to work."
            )
        }
        
        let now = Date()
        let sessionMinutes = max(0.0, last.timestamp.timeIntervalSince(first.timestamp) / 60.0)
        let isLateNight = isCurrentlyLateNight(date: now)
        
        // 1. Detect Coughing / Respiratory Strain
        var coughCount = 0
        for a in actions {
            if a.eventType == .audioTranscribed, let p = a.payload?.lowercased() {
                if p.contains("cough") || p.contains("throat") {
                    coughCount += 1
                }
            }
        }
        
        // 2. Compute Cognitive Dwell Slowdown (comparing first half vs second half)
        var dwellSlowdownPercent = 0.0
        let dwells = actions.compactMap { $0.dwellDuration }
        if dwells.count >= 20 {
            let half = dwells.count / 2
            let firstHalfAvg = dwells[0..<half].reduce(0.0, +) / Double(half)
            let secondHalfAvg = dwells[half...].reduce(0.0, +) / Double(dwells.count - half)
            if firstHalfAvg > 0 {
                dwellSlowdownPercent = max(0.0, ((secondHalfAvg - firstHalfAvg) / firstHalfAvg) * 100.0)
            }
        }
        
        // 3. Typo Surge Calculation
        let totalRevisions = actions.compactMap { $0.revisionCount }.reduce(0, +)
        let revisionsPerMinute = sessionMinutes > 0 ? Double(totalRevisions) / sessionMinutes : 0.0
        
        // 4. Synthesize Fatigue Level
        let level: FatigueLevel
        var recommendation: String
        
        if (sessionMinutes >= 180 && isLateNight) || sessionMinutes >= 240 || (dwellSlowdownPercent >= 50.0 && revisionsPerMinute >= 10.0) {
            level = .exhausted
            recommendation = "🚨 High cognitive exhaustion detected. Continuous late-night session (> \(Int(sessionMinutes))m) with elevated typing errors. Step away from screen and rest."
        } else if sessionMinutes >= 120 || (isLateNight && sessionMinutes >= 60) || dwellSlowdownPercent >= 30.0 {
            level = .elevated
            recommendation = "⚠️ Cognitive fatigue elevated. Reaction times are slowing down by \(Int(dwellSlowdownPercent))%. Take a 10-minute break away from screens."
        } else if sessionMinutes >= 60 {
            level = .moderate
            recommendation = "Session running over 1 hour. Consider looking at something 20 feet away for eye relaxation."
        } else {
            level = .fresh
            recommendation = "Cognitive energy and focus are high."
        }
        
        if coughCount >= 2 {
            recommendation += " Vocal strain/coughing detected (\(coughCount) times) — hydrate and rest your voice."
        }
        
        return HealthAssessment(
            fatigueLevel: level,
            continuousSessionMinutes: sessionMinutes,
            isLateNightWork: isLateNight,
            cognitiveDwellSlowdownPercent: dwellSlowdownPercent,
            vocalStrainDetected: coughCount >= 2,
            coughCount: coughCount,
            recommendation: recommendation
        )
    }
    
    private static func isCurrentlyLateNight(date: Date = Date()) -> Bool {
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= 0 && hour < 6
    }
}
