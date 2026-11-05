import Foundation
import CortexCore
import Layer2_DataEngine

/// Central coordinator of Layer 3: Cognitive Understanding & State Reasoning.
/// Fuses multi-modal telemetry streams from Layer 2 to infer user mood, physical fatigue,
/// topic confidence, deep work focus, cognitive load, meeting dynamics, and active intent.
public final class UnderstandingEngine: @unchecked Sendable {
    public static let shared = UnderstandingEngine()
    
    private let dataEngine: DataEngine
    private let lock = NSLock()
    private var lastComputedProfile: CognitiveProfile?
    private var lastEvaluationTime: Date = Date()
    
    public init(dataEngine: DataEngine = .shared) {
        self.dataEngine = dataEngine
    }
    
    /// Evaluates the user's current cognitive state across all cognitive dimensions over a sliding window.
    public func evaluateCurrentState(windowMinutes: Double = 30.0) -> CognitiveProfile {
        let now = Date()
        var actions = dataEngine.queryAPI.queryRecent(duration: windowMinutes * 60.0)
        if actions.isEmpty {
            actions = dataEngine.queryAPI.queryRecent(duration: 4.0 * 3600.0)
        }
        
        let mood = MoodAnalyzer.analyze(recentActions: actions)
        let health = FatigueDetector.evaluate(actions: actions)
        let confidence = ConfidenceScorer.evaluate(actions: actions)
        let intent = IntentSynthesizer.synthesize(actions: actions)
        let focus = FocusAnalyzer.analyze(actions: actions)
        let load = CognitiveLoadEstimator.evaluate(actions: actions)
        let meeting = MeetingDynamicsAnalyzer.analyze(actions: actions)
        let indecision = IndecisionDetector.detect(actions: actions)
        let memory = WorkingMemoryTracker.track(actions: actions)
        let warmup = CognitiveWarmupGenerator.generate(actions: actions, intent: intent, now: now)
        let causal = CausalEventLinker.linkEvents(actions: actions)
        
        // Synthesize Actionable Alerts
        var alerts: [String] = []
        if health.fatigueLevel == .exhausted {
            alerts.append("🔴 Health Alert: Extreme cognitive fatigue. Past midnight with heavy typing friction. Rest recommended.")
        } else if health.fatigueLevel == .elevated {
            alerts.append("🟡 Fatigue Notice: Reaction times slowing down. Consider taking a 10-minute eye break.")
        }
        
        if health.vocalStrainDetected {
            alerts.append("🫁 Health Notice: Multiple cough/throat-clearing events detected (\(health.coughCount) times). Stay hydrated and consider taking a break from speaking.")
        }
        
        if focus.state == .rabbitHole {
            alerts.append("🐰 Rabbit-Hole Alert: \(focus.distractionTrigger ?? "Attention diverted away from core task").")
        } else if focus.state == .fragmented {
            alerts.append("⚡ Focus Fragmentation: High context switching (\(focus.contextSwitchCount) switches). Try single-tasking.")
        }
        
        if load.state == .saturated {
            alerts.append("🧠 Cognitive Overload: High error density and re-reading friction. Step back or run isolated unit tests.")
        }
        
        if let nudge = indecision.decisionNudge {
            alerts.append("🧭 Decision Nudge: \(nudge)")
        }
        
        if mood.state == .frustrated {
            alerts.append("⚠️ Cognitive Friction: High context thrashing or repeated error feedback detected in active task.")
        }
        
        let profile = CognitiveProfile(
            timestamp: now,
            mood: mood,
            health: health,
            topicConfidences: confidence,
            intent: intent,
            focus: focus,
            cognitiveLoad: load,
            meetingDynamics: meeting,
            indecision: indecision,
            workingMemory: memory,
            warmupBriefing: warmup,
            activeCausalChains: causal.chains,
            recentEpisodes: causal.episodes,
            actionableAlerts: alerts
        )
        
        lock.lock()
        self.lastComputedProfile = profile
        self.lastEvaluationTime = now
        lock.unlock()
        
        return profile
    }
    
    /// Generates an instant 3-bullet Cognitive Warmup briefing ("Where Was I?")
    public func generateCognitiveWarmup(windowMinutes: Double = 60.0) -> CognitiveWarmupBriefing {
        let now = Date()
        var actions = dataEngine.queryAPI.queryRecent(duration: windowMinutes * 60.0)
        if actions.isEmpty {
            actions = dataEngine.queryAPI.queryRecent(duration: 4.0 * 3600.0)
        }
        let intent = IntentSynthesizer.synthesize(actions: actions)
        return CognitiveWarmupGenerator.generate(actions: actions, intent: intent, now: now)
    }
    
    /// Returns the cached profile or generates a fresh one if older than 15 seconds.
    public func getLatestProfile() -> CognitiveProfile {
        lock.lock()
        let cached = lastComputedProfile
        let elapsed = Date().timeIntervalSince(lastEvaluationTime)
        lock.unlock()
        
        if let p = cached, elapsed < 15.0 {
            return p
        }
        return evaluateCurrentState()
    }
    
    /// Formats the cognitive profile into a comprehensive, human-readable markdown briefing.
    public func formatMarkdownBriefing(profile: CognitiveProfile) -> String {
        var md = """
        # 🧠 Cognitive State Briefing (\(DateFormatter.localizedString(from: profile.timestamp, dateStyle: .none, timeStyle: .medium)))
        
        ### 🎯 Active Purpose & Inferred Goal
        - **Primary Mission**: \(profile.intent.primaryGoal)
        - **Current Task**: \(profile.intent.activeTask)
        - **Status**: `\(profile.intent.status.rawValue.uppercased())`
        - **Context Resumption Hint**: \(profile.intent.contextResumeHint)
        
        ### 🎯 Deep Work & Focus Integrity
        - **Focus State**: `\(profile.focus.state.rawValue.uppercased())` (Focus Score: \(Int(profile.focus.focusScore * 100))%)
        - **Context Switches**: \(profile.focus.contextSwitchCount) switches in window
        - **Evaluation**: \(profile.focus.evaluationSummary)
        """
        
        if let trigger = profile.focus.distractionTrigger {
            md += "\n- **Distraction Vector**: \(trigger)"
        }
        
        md += """
        
        
        ### ⚡ Cognitive Load & Complexity
        - **Load Level**: `\(profile.cognitiveLoad.state.rawValue.uppercased())` (Load Score: \(Int(profile.cognitiveLoad.loadScore * 100))%)
        - **Reading Oscillations**: \(profile.cognitiveLoad.reReadingOscillationCount) scroll oscillations
        - **Recommendation**: \(profile.cognitiveLoad.recommendation)
        
        ### 🎭 Mood & Emotional Flow
        - **State**: `\(profile.mood.state.rawValue.uppercased())` (Score: \(Int(profile.mood.score * 100))%)
        - **Context Thrashing**: \(String(format: "%.1f", profile.mood.contextThrashingRate)) window shifts/min
        - **Typo Revision Rate**: \(String(format: "%.1f", profile.mood.typoRevisionRate)) backspaces/min
        """
        
        if !profile.mood.contributingFactors.isEmpty {
            md += "\n- **Signals**: " + profile.mood.contributingFactors.joined(separator: "; ")
        }
        
        md += """
        
        
        ### 🩺 Health & Fatigue Status
        - **Fatigue Level**: `\(profile.health.fatigueLevel.rawValue.uppercased())`
        - **Continuous Session**: \(Int(profile.health.continuousSessionMinutes)) minutes
        - **Late-Night Work**: \(profile.health.isLateNightWork ? "Yes (Circadian strain active)" : "No")
        - **Vocal Strain**: \(profile.health.vocalStrainDetected ? "Detected (\(profile.health.coughCount) cough events recorded)" : "Nominal")
        - **Recommendation**: \(profile.health.recommendation)
        """
        
        if profile.meetingDynamics.isMeetingActive {
            md += """
            
            
            ### 🎙️ Meeting & Conversation Dynamics
            - **Platform**: \(profile.meetingDynamics.meetingPlatform ?? "Voice Call")
            - **Meeting Tone**: \(profile.meetingDynamics.meetingTone)
            - **Talk / Listen Ratio**: \(Int(profile.meetingDynamics.talkToListenRatio * 100))% Speaking / \(100 - Int(profile.meetingDynamics.talkToListenRatio * 100))% Listening
            """
            
            if !profile.meetingDynamics.extractedCommitments.isEmpty {
                md += "\n- **Detected Commitments / Action Items**:"
                for c in profile.meetingDynamics.extractedCommitments.prefix(4) {
                    let badge = c.isHighUrgency ? " [HIGH URGENCY]" : ""
                    md += "\n  * **\(c.speaker)**: \"\(c.text)\"\(badge)"
                }
            }
        }
        
        if profile.indecision.state != .decisive {
            md += """
            
            
            ### 🧭 Decision & Hesitation Dynamics
            - **State**: `\(profile.indecision.state.rawValue.uppercased())` (Hesitation: \(Int(profile.indecision.hesitationScore * 100))%)
            - **Ping-Pong Count**: \(profile.indecision.contextPingPongCount) oscillations
            """
            if let nudge = profile.indecision.decisionNudge {
                md += "\n- **Nudge**: \(nudge)"
            }
        }
        
        if !profile.workingMemory.activeConcepts.isEmpty || !profile.workingMemory.activeFiles.isEmpty {
            md += """
            
            
            ### 🗺️ Working Memory & Knowledge Graph
            - **Active Concepts**: \(profile.workingMemory.activeConcepts.prefix(6).joined(separator: ", "))
            - **Active Files**: \(profile.workingMemory.activeFiles.prefix(4).joined(separator: ", "))
            - **Mental Model**: \(profile.workingMemory.mentalModelSummary)
            """
        }
        
        if !profile.activeCausalChains.isEmpty {
            md += "\n\n### 🔗 Causal Event Chains & Narrative Episodes\n"
            for chain in profile.activeCausalChains.prefix(3) {
                let badge = chain.isResolved ? "✅ [RESOLVED]" : "⏳ [IN PROGRESS]"
                md += """
                - **\(chain.title)** \(badge)
                  * **Cause / Trigger**: \(chain.trigger.summary) (\(chain.trigger.appName))
                """
                if !chain.researchSteps.isEmpty {
                    md += "\n  * **Investigation**: \(chain.researchSteps.count) reference/doc lookup(s)"
                }
                if let action = chain.actionStep {
                    md += "\n  * **Action Taken**: \(action.summary)"
                }
                if let outcome = chain.outcomeStep {
                    md += "\n  * **Outcome**: \(outcome.summary)"
                }
                md += "\n  * **Narrative Synthesis**: *\(chain.causalExplanation)*\n"
            }
        }
        
        if !profile.topicConfidences.isEmpty {
            md += "\n\n### 🎓 Topic Confidence & Domain Mastery\n"
            for t in profile.topicConfidences.prefix(5) {
                let pct = Int(t.confidenceScore * 100)
                md += "- **\(t.topic)**: \(pct)% confidence — *\(t.evaluationSummary)*\n"
            }
        }
        
        if let warmup = profile.warmupBriefing, warmup.idleDurationMinutes > 2.0 {
            md += """
            
            
            ### ☕ Instant Cognitive Warmup ("Where Was I?")
            - **Idle Duration**: \(String(format: "%.1f", warmup.idleDurationMinutes)) minutes away
            - **Goal**: \(warmup.targetGoal)
            - **Last Thought/Friction**: \(warmup.lastObstacleOrThought)
            - **Immediate Next Step**: \(warmup.immediateNextAction)
            """
        }
        
        if !profile.actionableAlerts.isEmpty {
            md += "\n\n### 🚨 Actionable Alerts\n"
            for a in profile.actionableAlerts {
                md += "- \(a)\n"
            }
        }
        
        return md
    }
}
