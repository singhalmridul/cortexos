import Foundation
import CortexCore

// MARK: - Mood & Emotional State

public enum MoodState: String, Codable, Sendable {
    case flow = "flow"
    case calm = "calm"
    case focused = "focused"
    case hesitant = "hesitant"
    case frustrated = "frustrated"
    case fatigued = "fatigued"
    case anxious = "anxious"
}

public struct MoodAssessment: Codable, Sendable {
    public let state: MoodState
    public let score: Double // 0.0 (very low/negative) to 1.0 (peak flow/positive)
    public let contextThrashingRate: Double // app switches per minute
    public let typoRevisionRate: Double // backspaces per minute
    public let contributingFactors: [String]
    public let summaryJustification: String
    
    public init(
        state: MoodState,
        score: Double,
        contextThrashingRate: Double = 0.0,
        typoRevisionRate: Double = 0.0,
        contributingFactors: [String] = [],
        summaryJustification: String = ""
    ) {
        self.state = state
        self.score = score
        self.contextThrashingRate = contextThrashingRate
        self.typoRevisionRate = typoRevisionRate
        self.contributingFactors = contributingFactors
        self.summaryJustification = summaryJustification
    }
}

// MARK: - Health, Energy & Fatigue

public enum FatigueLevel: String, Codable, Sendable {
    case fresh = "fresh"
    case moderate = "moderate"
    case elevated = "elevated"
    case exhausted = "exhausted"
}

public struct HealthAssessment: Codable, Sendable {
    public let fatigueLevel: FatigueLevel
    public let continuousSessionMinutes: Double
    public let isLateNightWork: Bool
    public let cognitiveDwellSlowdownPercent: Double
    public let vocalStrainDetected: Bool
    public let coughCount: Int
    public let recommendation: String
    
    public init(
        fatigueLevel: FatigueLevel,
        continuousSessionMinutes: Double,
        isLateNightWork: Bool,
        cognitiveDwellSlowdownPercent: Double = 0.0,
        vocalStrainDetected: Bool = false,
        coughCount: Int = 0,
        recommendation: String = "All biometrics nominal."
    ) {
        self.fatigueLevel = fatigueLevel
        self.continuousSessionMinutes = continuousSessionMinutes
        self.isLateNightWork = isLateNightWork
        self.cognitiveDwellSlowdownPercent = cognitiveDwellSlowdownPercent
        self.vocalStrainDetected = vocalStrainDetected
        self.coughCount = coughCount
        self.recommendation = recommendation
    }
}

// MARK: - Topic Mastery & Confidence

public struct TopicConfidence: Codable, Sendable, Identifiable {
    public var id: String { topic }
    public let topic: String
    public let confidenceScore: Double // 0.0 (very uncertain) to 1.0 (mastery/high confidence)
    public let hesitationRatio: Double // ratio of backspaces and hedging words
    public let documentationLookupCount: Int
    public let evaluationSummary: String
    
    public init(
        topic: String,
        confidenceScore: Double,
        hesitationRatio: Double,
        documentationLookupCount: Int,
        evaluationSummary: String
    ) {
        self.topic = topic
        self.confidenceScore = confidenceScore
        self.hesitationRatio = hesitationRatio
        self.documentationLookupCount = documentationLookupCount
        self.evaluationSummary = evaluationSummary
    }
}

// MARK: - Inferred Purpose & Intent

public enum GoalStatus: String, Codable, Sendable {
    case inProgress = "in_progress"
    case blocked = "blocked"
    case completed = "completed"
    case wandering = "wandering"
}

public struct InferredIntent: Codable, Sendable {
    public let primaryGoal: String
    public let activeTask: String
    public let status: GoalStatus
    public let keyEntities: [String]
    public let blockers: [String]
    public let contextResumeHint: String
    
    public init(
        primaryGoal: String,
        activeTask: String,
        status: GoalStatus,
        keyEntities: [String] = [],
        blockers: [String] = [],
        contextResumeHint: String = ""
    ) {
        self.primaryGoal = primaryGoal
        self.activeTask = activeTask
        self.status = status
        self.keyEntities = keyEntities
        self.blockers = blockers
        self.contextResumeHint = contextResumeHint
    }
}

// MARK: - Deep Work & Focus Integrity

public enum FocusState: String, Codable, Sendable {
    case deepFlow = "deep_flow"
    case shallowWork = "shallow_work"
    case fragmented = "fragmented"
    case rabbitHole = "rabbit_hole"
}

public struct FocusAssessment: Codable, Sendable {
    public let state: FocusState
    public let focusScore: Double // 0.0 (highly distracted) to 1.0 (undivided focus)
    public let contextSwitchCount: Int
    public let rabbitHoleDetected: Bool
    public let distractionTrigger: String?
    public let evaluationSummary: String
    
    public init(
        state: FocusState,
        focusScore: Double,
        contextSwitchCount: Int,
        rabbitHoleDetected: Bool = false,
        distractionTrigger: String? = nil,
        evaluationSummary: String = "Focus nominal"
    ) {
        self.state = state
        self.focusScore = focusScore
        self.contextSwitchCount = contextSwitchCount
        self.rabbitHoleDetected = rabbitHoleDetected
        self.distractionTrigger = distractionTrigger
        self.evaluationSummary = evaluationSummary
    }
}

// MARK: - Cognitive Load & Information Complexity

public enum CognitiveLoadState: String, Codable, Sendable {
    case optimal = "optimal"
    case moderate = "moderate"
    case heavy = "heavy"
    case saturated = "saturated"
}

public struct CognitiveLoadAssessment: Codable, Sendable {
    public let state: CognitiveLoadState
    public let loadScore: Double // 0.0 (light) to 1.0 (information overload)
    public let reReadingOscillationCount: Int
    public let errorFrictionScore: Double
    public let recommendation: String
    
    public init(
        state: CognitiveLoadState,
        loadScore: Double,
        reReadingOscillationCount: Int = 0,
        errorFrictionScore: Double = 0.0,
        recommendation: String = "Information processing capacity is clear."
    ) {
        self.state = state
        self.loadScore = loadScore
        self.reReadingOscillationCount = reReadingOscillationCount
        self.errorFrictionScore = errorFrictionScore
        self.recommendation = recommendation
    }
}

// MARK: - Meeting & Conversation Dynamics

public struct CommitmentItem: Codable, Sendable, Identifiable {
    public var id: String { "\(timestamp.timeIntervalSince1970)_\(text.prefix(20))" }
    public let speaker: String // "You" or "Counterparty"
    public let text: String
    public let timestamp: Date
    public let isHighUrgency: Bool
    
    public init(speaker: String, text: String, timestamp: Date = Date(), isHighUrgency: Bool = false) {
        self.speaker = speaker
        self.text = text
        self.timestamp = timestamp
        self.isHighUrgency = isHighUrgency
    }
}

public struct MeetingDynamicsAssessment: Codable, Sendable {
    public let isMeetingActive: Bool
    public let meetingPlatform: String? // "Zoom", "Google Meet", "Teams", "FaceTime", etc.
    public let talkToListenRatio: Double // 0.0 (listening only) to 1.0 (speaking only)
    public let meetingTone: String // "Collaborative", "Status Review", "Technical Alignment", "Presentation"
    public let extractedCommitments: [CommitmentItem]
    
    public init(
        isMeetingActive: Bool,
        meetingPlatform: String? = nil,
        talkToListenRatio: Double = 0.5,
        meetingTone: String = "Inactive",
        extractedCommitments: [CommitmentItem] = []
    ) {
        self.isMeetingActive = isMeetingActive
        self.meetingPlatform = meetingPlatform
        self.talkToListenRatio = talkToListenRatio
        self.meetingTone = meetingTone
        self.extractedCommitments = extractedCommitments
    }
}

// MARK: - Indecision & Decision Bottlenecks

public enum IndecisionState: String, Codable, Sendable {
    case decisive = "decisive"
    case exploring = "exploring"
    case hesitating = "hesitating"
    case paralyzed = "paralyzed"
}

public struct IndecisionAssessment: Codable, Sendable {
    public let state: IndecisionState
    public let hesitationScore: Double // 0.0 (rapid action) to 1.0 (severe hesitation)
    public let contextPingPongCount: Int // switching back & forth between 2 views without typing
    public let lingeringElement: String? // e.g. "Submit Button", "PR Merge"
    public let decisionNudge: String?
    
    public init(
        state: IndecisionState,
        hesitationScore: Double,
        contextPingPongCount: Int = 0,
        lingeringElement: String? = nil,
        decisionNudge: String? = nil
    ) {
        self.state = state
        self.hesitationScore = hesitationScore
        self.contextPingPongCount = contextPingPongCount
        self.lingeringElement = lingeringElement
        self.decisionNudge = decisionNudge
    }
}

// MARK: - Working Memory & Knowledge Graph

public struct WorkingMemoryAssessment: Codable, Sendable {
    public let activeConcepts: [String]
    public let activeFiles: [String]
    public let activeEntities: [String]
    public let mentalModelSummary: String
    
    public init(
        activeConcepts: [String] = [],
        activeFiles: [String] = [],
        activeEntities: [String] = [],
        mentalModelSummary: String = "Working memory clear."
    ) {
        self.activeConcepts = activeConcepts
        self.activeFiles = activeFiles
        self.activeEntities = activeEntities
        self.mentalModelSummary = mentalModelSummary
    }
}

// MARK: - Instant Cognitive Warmup ("Where Was I?")

public struct CognitiveWarmupBriefing: Codable, Sendable {
    public let idleDurationMinutes: Double
    public let targetGoal: String
    public let lastObstacleOrThought: String
    public let immediateNextAction: String
    
    public init(
        idleDurationMinutes: Double,
        targetGoal: String,
        lastObstacleOrThought: String,
        immediateNextAction: String
    ) {
        self.idleDurationMinutes = idleDurationMinutes
        self.targetGoal = targetGoal
        self.lastObstacleOrThought = lastObstacleOrThought
        self.immediateNextAction = immediateNextAction
    }
}

// MARK: - Causal Chains & Narrative Episodes

public enum CausalChainType: String, Codable, Sendable {
    case debugAndFix = "debug_and_fix"
    case conversationalFulfillment = "conversational_fulfillment"
    case explorationToSynthesis = "exploration_to_synthesis"
    case distractionDiversion = "distraction_diversion"
    case sequentialTask = "sequential_task"
}

public struct CausalStep: Codable, Sendable, Identifiable {
    public let id: UUID
    public let timestamp: Date
    public let eventType: EventType
    public let appName: String
    public let summary: String
    public let snippet: String?
    
    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        eventType: EventType,
        appName: String,
        summary: String,
        snippet: String? = nil
    ) {
        self.id = id
        self.timestamp = timestamp
        self.eventType = eventType
        self.appName = appName
        self.summary = summary
        self.snippet = snippet
    }
}

public struct CausalChain: Codable, Sendable, Identifiable {
    public let id: UUID
    public let type: CausalChainType
    public let title: String
    public let trigger: CausalStep
    public let researchSteps: [CausalStep]
    public let actionStep: CausalStep?
    public let outcomeStep: CausalStep?
    public let isResolved: Bool
    public let causalExplanation: String
    
    public init(
        id: UUID = UUID(),
        type: CausalChainType,
        title: String,
        trigger: CausalStep,
        researchSteps: [CausalStep] = [],
        actionStep: CausalStep? = nil,
        outcomeStep: CausalStep? = nil,
        isResolved: Bool = false,
        causalExplanation: String
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.trigger = trigger
        self.researchSteps = researchSteps
        self.actionStep = actionStep
        self.outcomeStep = outcomeStep
        self.isResolved = isResolved
        self.causalExplanation = causalExplanation
    }
}

public struct NarrativeEpisode: Codable, Sendable, Identifiable {
    public let id: UUID
    public let startTime: Date
    public let endTime: Date
    public let title: String
    public let summary: String
    public let primaryApps: [String]
    public let causalChains: [CausalChain]
    public let durationMinutes: Double
    
    public init(
        id: UUID = UUID(),
        startTime: Date,
        endTime: Date,
        title: String,
        summary: String,
        primaryApps: [String],
        causalChains: [CausalChain] = [],
        durationMinutes: Double
    ) {
        self.id = id
        self.startTime = startTime
        self.endTime = endTime
        self.title = title
        self.summary = summary
        self.primaryApps = primaryApps
        self.causalChains = causalChains
        self.durationMinutes = durationMinutes
    }
}

// MARK: - Full Cognitive Profile

public struct CognitiveProfile: Codable, Sendable {
    public let timestamp: Date
    public let mood: MoodAssessment
    public let health: HealthAssessment
    public let topicConfidences: [TopicConfidence]
    public let intent: InferredIntent
    public let focus: FocusAssessment
    public let cognitiveLoad: CognitiveLoadAssessment
    public let meetingDynamics: MeetingDynamicsAssessment
    public let indecision: IndecisionAssessment
    public let workingMemory: WorkingMemoryAssessment
    public let warmupBriefing: CognitiveWarmupBriefing?
    public let activeCausalChains: [CausalChain]
    public let recentEpisodes: [NarrativeEpisode]
    public let actionableAlerts: [String]
    
    public init(
        timestamp: Date = Date(),
        mood: MoodAssessment,
        health: HealthAssessment,
        topicConfidences: [TopicConfidence],
        intent: InferredIntent,
        focus: FocusAssessment = FocusAssessment(state: .deepFlow, focusScore: 0.9, contextSwitchCount: 1),
        cognitiveLoad: CognitiveLoadAssessment = CognitiveLoadAssessment(state: .optimal, loadScore: 0.2),
        meetingDynamics: MeetingDynamicsAssessment = MeetingDynamicsAssessment(isMeetingActive: false),
        indecision: IndecisionAssessment = IndecisionAssessment(state: .decisive, hesitationScore: 0.1),
        workingMemory: WorkingMemoryAssessment = WorkingMemoryAssessment(),
        warmupBriefing: CognitiveWarmupBriefing? = nil,
        activeCausalChains: [CausalChain] = [],
        recentEpisodes: [NarrativeEpisode] = [],
        actionableAlerts: [String] = []
    ) {
        self.timestamp = timestamp
        self.mood = mood
        self.health = health
        self.topicConfidences = topicConfidences
        self.intent = intent
        self.focus = focus
        self.cognitiveLoad = cognitiveLoad
        self.meetingDynamics = meetingDynamics
        self.indecision = indecision
        self.workingMemory = workingMemory
        self.warmupBriefing = warmupBriefing
        self.activeCausalChains = activeCausalChains
        self.recentEpisodes = recentEpisodes
        self.actionableAlerts = actionableAlerts
    }
}

