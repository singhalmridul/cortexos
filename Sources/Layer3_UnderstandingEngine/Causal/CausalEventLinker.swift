import Foundation
import CortexCore

public enum CausalEventLinker {
    
    private static let errorTriggers = [
        "error:", "failed", "failure", "fatal", "exception", "crash", "segmentation fault", "cannot find"
    ]
    
    private static let requestTriggers = [
        "can you", "could you", "please send", "please check", "take a look", "review the", "share the"
    ]
    
    private static let successMarkers = [
        "passed", "success", "build complete", "succeeded", "exit code 0", "ok", "done"
    ]
    
    /// Analyzes chronological actions and links them into causal chains and narrative episodes.
    public static func linkEvents(actions: [ObservedAction]) -> (chains: [CausalChain], episodes: [NarrativeEpisode]) {
        guard !actions.isEmpty else { return ([], []) }
        
        var chains: [CausalChain] = []
        var currentTriggerAction: ObservedAction? = nil
        var currentResearch: [CausalStep] = []
        var currentActionStep: CausalStep? = nil
        
        for action in actions {
            let payload = (action.payload ?? "").lowercased()
            let title = (action.element.title ?? "").lowercased()
            let combined = "\(payload) \(title)"
            
            // 1. Check for Error / Failure Trigger
            if currentTriggerAction == nil && errorTriggers.contains(where: { combined.contains($0) }) {
                currentTriggerAction = action
                currentResearch.removeAll()
                currentActionStep = nil
                continue
            }
            
            // 2. Check for Spoken Request Trigger (Cross-Modal)
            if currentTriggerAction == nil && action.eventType == .audioTranscribed && requestTriggers.contains(where: { combined.contains($0) }) {
                currentTriggerAction = action
                currentResearch.removeAll()
                currentActionStep = nil
                continue
            }
            
            // If we have an active trigger, track progression:
            if let trigger = currentTriggerAction {
                let isBrowser = action.appName.lowercased().contains("chrome") ||
                                action.appName.lowercased().contains("safari") ||
                                action.appName.lowercased().contains("arc")
                
                let isIDE = action.appName.lowercased().contains("xcode") ||
                            action.appName.lowercased().contains("antigravity") ||
                            action.appName.lowercased().contains("cursor") ||
                            action.appName.lowercased().contains("code")
                
                // Research step (Searching or reading docs)
                if isBrowser && (action.eventType == .screenContext || action.eventType == .onScreenText || action.eventType == .textInput) {
                    let step = CausalStep(
                        timestamp: action.timestamp,
                        eventType: action.eventType,
                        appName: action.appName,
                        summary: "Consulted web reference or documentation in \(action.appName)",
                        snippet: action.payload?.prefix(80).description
                    )
                    currentResearch.append(step)
                }
                
                // Action step (Editing code or executing commands)
                if isIDE && (action.eventType == .textInput || action.eventType == .mouseClick) {
                    currentActionStep = CausalStep(
                        timestamp: action.timestamp,
                        eventType: action.eventType,
                        appName: action.appName,
                        summary: "Applied modifications in \(action.appName) (\(action.windowTitle))",
                        snippet: action.payload?.prefix(80).description
                    )
                }
                
                // Outcome step (Verification or Success)
                let isSuccess = successMarkers.contains(where: { combined.contains($0) })
                if isSuccess || action.timestamp.timeIntervalSince(trigger.timestamp) > 900.0 { // 15 min boundary
                    let outcome = CausalStep(
                        timestamp: action.timestamp,
                        eventType: action.eventType,
                        appName: action.appName,
                        summary: isSuccess ? "Resolution verified: Action succeeded" : "Session progressed",
                        snippet: action.payload?.prefix(80).description
                    )
                    
                    let isDebug = trigger.payload?.lowercased().contains("error") ?? false || trigger.appName.lowercased().contains("terminal")
                    let chainType: CausalChainType = isDebug ? .debugAndFix : .conversationalFulfillment
                    
                    let explanation = isDebug
                        ? "Triggered by error in \(trigger.appName). Researched solution across \(currentResearch.count) source(s), applied code changes in \(currentActionStep?.appName ?? "IDE"), and verified resolution."
                        : "Triggered by request in \(trigger.appName). Fulfilled action in \(currentActionStep?.appName ?? "workspace")."
                    
                    let chain = CausalChain(
                        type: chainType,
                        title: isDebug ? "Error Diagnosis & Resolution" : "Conversational Request Fulfillment",
                        trigger: CausalStep(
                            timestamp: trigger.timestamp,
                            eventType: trigger.eventType,
                            appName: trigger.appName,
                            summary: "Initiating event in \(trigger.appName)",
                            snippet: trigger.payload?.prefix(100).description
                        ),
                        researchSteps: currentResearch,
                        actionStep: currentActionStep,
                        outcomeStep: outcome,
                        isResolved: isSuccess,
                        causalExplanation: explanation
                    )
                    chains.append(chain)
                    
                    currentTriggerAction = nil
                    currentResearch.removeAll()
                    currentActionStep = nil
                }
            }
        }
        
        // Group all actions into Narrative Episodes
        let episodes = synthesizeEpisodes(actions: actions, chains: chains)
        return (chains, episodes)
    }
    
    private static func synthesizeEpisodes(actions: [ObservedAction], chains: [CausalChain]) -> [NarrativeEpisode] {
        guard let first = actions.first, let last = actions.last else { return [] }
        
        let apps = Array(Set(actions.map { $0.appName })).sorted()
        let duration = max(1.0, last.timestamp.timeIntervalSince(first.timestamp) / 60.0)
        
        var title = "Continuous Cognitive Session"
        var summary = "Active engagement across \(apps.joined(separator: ", "))."
        
        if let firstChain = chains.first {
            title = firstChain.title
            summary = firstChain.causalExplanation
        } else if let topApp = apps.first {
            title = "Focused Work in \(topApp)"
            summary = "Direct execution without major blockers or recorded error cascades."
        }
        
        let episode = NarrativeEpisode(
            startTime: first.timestamp,
            endTime: last.timestamp,
            title: title,
            summary: summary,
            primaryApps: apps,
            causalChains: chains,
            durationMinutes: duration
        )
        
        return [episode]
    }
}
