import Foundation
import CortexCore

public enum CognitiveWarmupGenerator {
    
    public static func generate(
        actions: [ObservedAction],
        intent: InferredIntent,
        now: Date = Date()
    ) -> CognitiveWarmupBriefing {
        guard let lastAction = actions.last else {
            return CognitiveWarmupBriefing(
                idleDurationMinutes: 0.0,
                targetGoal: "Ready to start a new session",
                lastObstacleOrThought: "No prior activity recorded yet.",
                immediateNextAction: "Open your project in your editor to begin."
            )
        }
        
        let idleSeconds = max(0.0, now.timeIntervalSince(lastAction.timestamp))
        let idleMinutes = idleSeconds / 60.0
        
        // Find last status or obstacle in clean English
        var lastStatus = "Steady execution with clean builds and no blocking errors."
        for action in actions.reversed() {
            let payload = (action.payload ?? "").lowercased()
            if payload.contains("error:") || payload.contains("failed") || payload.contains("exception") {
                if payload.contains("screencapturekit") {
                    lastStatus = "Recently encountered an issue in ScreenCaptureKit audio feed."
                } else if payload.contains("expected") || payload.contains("separator") {
                    lastStatus = "Recently resolved a code syntax fix before compiling."
                } else if payload.contains("build failed") {
                    lastStatus = "Recently resolved a compilation error."
                } else {
                    lastStatus = "Encountered a small code issue that needed fixing."
                }
                break
            } else if payload.contains("build complete") || payload.contains("passed") {
                lastStatus = "All recent code builds and unit tests completed successfully."
                break
            }
        }
        
        // Goal and Next Action in clean English
        let targetGoal = intent.primaryGoal.isEmpty ? "Active Development Session" : intent.primaryGoal
        let nextAction = intent.contextResumeHint.isEmpty ? "Continue your work in \(lastAction.appName)." : intent.contextResumeHint
        
        return CognitiveWarmupBriefing(
            idleDurationMinutes: idleMinutes,
            targetGoal: targetGoal,
            lastObstacleOrThought: lastStatus,
            immediateNextAction: nextAction
        )
    }
}
