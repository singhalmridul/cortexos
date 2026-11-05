import XCTest
@testable import CortexCore
@testable import Layer2_DataEngine
@testable import Layer3_UnderstandingEngine

final class UnderstandingEngineTests: XCTestCase {
    
    func testMoodAnalyzerFlowVsFrustration() {
        let now = Date()
        
        // 1. Frustrated actions with error messages and high revisions
        let frustratedActions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-10),
                eventType: .textInput,
                appName: "Terminal",
                windowTitle: "zsh",
                element: UIElementMetadata(role: "AXTextArea"),
                payload: "why is this failing with error: connection refused",
                revisionCount: 15,
                frictionFlag: "High Revision"
            ),
            ObservedAction(
                timestamp: now.addingTimeInterval(-5),
                eventType: .appSwitched,
                appName: "Chrome",
                windowTitle: "StackOverflow - connection refused",
                element: UIElementMetadata(role: "AXWindow")
            )
        ]
        
        let frustratedAssessment = MoodAnalyzer.analyze(recentActions: frustratedActions)
        XCTAssertEqual(frustratedAssessment.state, .frustrated)
        XCTAssertTrue(frustratedAssessment.score < 0.5)
        
        // 2. Flow actions with steady typing and completion
        let flowActions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-400),
                eventType: .textInput,
                appName: "Xcode",
                windowTitle: "DataEngine.swift",
                element: UIElementMetadata(role: "AXTextView"),
                payload: "func calculateMetrics() -> Double { return 42.0 }",
                revisionCount: 0
            ),
            ObservedAction(
                timestamp: now.addingTimeInterval(-100),
                eventType: .textInput,
                appName: "Xcode",
                windowTitle: "DataEngine.swift",
                element: UIElementMetadata(role: "AXTextView"),
                payload: "All tests passed with success",
                revisionCount: 1
            )
        ]
        
        let flowAssessment = MoodAnalyzer.analyze(recentActions: flowActions)
        XCTAssertTrue(flowAssessment.state == .flow || flowAssessment.state == .focused)
        XCTAssertTrue(flowAssessment.score >= 0.8)
    }
    
    func testFatigueDetectorSessionAndCoughing() {
        let now = Date()
        
        // 3-hour session with coughing
        let actions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-180 * 60),
                eventType: .mouseClick,
                appName: "IDE",
                windowTitle: "Project",
                element: UIElementMetadata(role: "AXButton"),
                dwellDuration: 2.0
            ),
            ObservedAction(
                timestamp: now.addingTimeInterval(-10 * 60),
                eventType: .audioTranscribed,
                appName: "IDE",
                windowTitle: "Project",
                element: UIElementMetadata(role: "AudioSpeech"),
                payload: "Spoken Speech: \"[coughing] let me drink some water\"",
                dwellDuration: 8.0
            ),
            ObservedAction(
                timestamp: now,
                eventType: .mouseClick,
                appName: "IDE",
                windowTitle: "Project",
                element: UIElementMetadata(role: "AXButton"),
                dwellDuration: 9.0
            )
        ]
        
        let assessment = FatigueDetector.evaluate(actions: actions)
        XCTAssertTrue(assessment.continuousSessionMinutes >= 170.0)
        XCTAssertTrue(assessment.coughCount >= 1)
        XCTAssertTrue(assessment.fatigueLevel == .elevated || assessment.fatigueLevel == .exhausted)
    }
    
    func testConfidenceScorerFluencyVsHedging() {
        let now = Date()
        
        let hesitantActions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-20),
                eventType: .textInput,
                appName: "Chrome",
                windowTitle: "Google Meet",
                element: UIElementMetadata(role: "AXTextField"),
                payload: "maybe we could try this I guess but not sure",
                revisionCount: 10
            ),
            ObservedAction(
                timestamp: now.addingTimeInterval(-10),
                eventType: .textInput,
                appName: "Chrome",
                windowTitle: "Google Meet",
                element: UIElementMetadata(role: "AXTextField"),
                payload: "perhaps the server is down",
                revisionCount: 8
            )
        ]
        
        let confidences = ConfidenceScorer.evaluate(actions: hesitantActions)
        XCTAssertFalse(confidences.isEmpty)
        if let first = confidences.first {
            XCTAssertTrue(first.confidenceScore < 0.70)
            XCTAssertTrue(first.hesitationRatio > 0.0)
        }
    }
    
    func testFocusAnalyzerRabbitHoleVsDeepFlow() {
        let now = Date()
        
        // Deep flow actions in IDE
        let deepFlowActions = [
            ObservedAction(timestamp: now.addingTimeInterval(-120), eventType: .screenContext, appName: "Xcode", windowTitle: "Second Brain — DataEngine.swift", element: UIElementMetadata(role: "AXWindow")),
            ObservedAction(timestamp: now.addingTimeInterval(-60), eventType: .screenContext, appName: "Xcode", windowTitle: "Second Brain — DataEngine.swift", element: UIElementMetadata(role: "AXWindow")),
            ObservedAction(timestamp: now, eventType: .screenContext, appName: "Terminal", windowTitle: "swift test", element: UIElementMetadata(role: "AXWindow"))
        ]
        let flowResult = FocusAnalyzer.analyze(actions: deepFlowActions)
        XCTAssertEqual(flowResult.state, .deepFlow)
        XCTAssertFalse(flowResult.rabbitHoleDetected)
        XCTAssertTrue(flowResult.focusScore >= 0.8)
        
        // Rabbit hole diversion
        let rabbitHoleActions = [
            ObservedAction(timestamp: now.addingTimeInterval(-300), eventType: .screenContext, appName: "Xcode", windowTitle: "Error in build", element: UIElementMetadata(role: "AXWindow")),
            ObservedAction(timestamp: now.addingTimeInterval(-200), eventType: .screenContext, appName: "Chrome", windowTitle: "Reddit: Front page", element: UIElementMetadata(role: "AXWindow"), payload: "reddit.com"),
            ObservedAction(timestamp: now.addingTimeInterval(-100), eventType: .screenContext, appName: "Chrome", windowTitle: "Reddit: Comments", element: UIElementMetadata(role: "AXWindow"), payload: "reddit.com"),
            ObservedAction(timestamp: now, eventType: .screenContext, appName: "Chrome", windowTitle: "YouTube - video", element: UIElementMetadata(role: "AXWindow"), payload: "youtube.com")
        ]
        let rabbitResult = FocusAnalyzer.analyze(actions: rabbitHoleActions)
        XCTAssertEqual(rabbitResult.state, .rabbitHole)
        XCTAssertTrue(rabbitResult.rabbitHoleDetected)
        XCTAssertNotNil(rabbitResult.distractionTrigger)
    }
    
    func testCognitiveLoadEstimator() {
        let now = Date()
        let highLoadActions = [
            ObservedAction(timestamp: now.addingTimeInterval(-30), eventType: .mouseScroll, appName: "Terminal", windowTitle: "build log", element: UIElementMetadata(role: "AXScrollArea"), payload: "error: segmentation fault"),
            ObservedAction(timestamp: now.addingTimeInterval(-20), eventType: .mouseScroll, appName: "Terminal", windowTitle: "build log", element: UIElementMetadata(role: "AXScrollArea"), payload: "failed to compile"),
            ObservedAction(timestamp: now.addingTimeInterval(-10), eventType: .mouseScroll, appName: "Terminal", windowTitle: "build log", element: UIElementMetadata(role: "AXScrollArea"), payload: "crash in task"),
            ObservedAction(timestamp: now, eventType: .textInput, appName: "Terminal", windowTitle: "zsh", element: UIElementMetadata(role: "AXTextArea"))
        ]
        let loadAssessment = CognitiveLoadEstimator.evaluate(actions: highLoadActions)
        XCTAssertTrue(loadAssessment.loadScore > 0.4)
        XCTAssertTrue(loadAssessment.errorFrictionScore > 0.0)
    }
    
    func testMeetingDynamicsAndCommitments() {
        let now = Date()
        let meetingActions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-60),
                eventType: .audioTranscribed,
                appName: "zoom.us",
                windowTitle: "Sprint Planning",
                element: UIElementMetadata(role: "AudioSpeech", title: "Microphone"),
                payload: "Spoken Speech: \"I will send the architecture design doc by tomorrow EOD\""
            ),
            ObservedAction(
                timestamp: now.addingTimeInterval(-30),
                eventType: .audioTranscribed,
                appName: "zoom.us",
                windowTitle: "Sprint Planning",
                element: UIElementMetadata(role: "AudioSpeech", title: "System Audio"),
                payload: "Spoken Speech: \"Sounds great, we will review it in our next sync\""
            )
        ]
        
        let meetingResult = MeetingDynamicsAnalyzer.analyze(actions: meetingActions)
        XCTAssertTrue(meetingResult.isMeetingActive)
        XCTAssertEqual(meetingResult.meetingPlatform, "zoom.us")
        XCTAssertFalse(meetingResult.extractedCommitments.isEmpty)
        
        let firstCommitment = meetingResult.extractedCommitments.first
        XCTAssertEqual(firstCommitment?.speaker, "You")
        XCTAssertTrue(firstCommitment?.isHighUrgency ?? false)
    }
    
    func testIndecisionDetectorPingPong() {
        let now = Date()
        // Oscillating between Slack and Xcode 6 times with 0 keystrokes
        let pingPongActions = [
            ObservedAction(timestamp: now.addingTimeInterval(-50), eventType: .screenContext, appName: "Slack", windowTitle: "#general", element: UIElementMetadata(role: "AXWindow")),
            ObservedAction(timestamp: now.addingTimeInterval(-40), eventType: .screenContext, appName: "Xcode", windowTitle: "main.swift", element: UIElementMetadata(role: "AXWindow")),
            ObservedAction(timestamp: now.addingTimeInterval(-30), eventType: .screenContext, appName: "Slack", windowTitle: "#general", element: UIElementMetadata(role: "AXWindow")),
            ObservedAction(timestamp: now.addingTimeInterval(-20), eventType: .screenContext, appName: "Xcode", windowTitle: "main.swift", element: UIElementMetadata(role: "AXWindow")),
            ObservedAction(timestamp: now.addingTimeInterval(-10), eventType: .screenContext, appName: "Slack", windowTitle: "#general", element: UIElementMetadata(role: "AXWindow")),
            ObservedAction(timestamp: now, eventType: .screenContext, appName: "Xcode", windowTitle: "main.swift", element: UIElementMetadata(role: "AXWindow"))
        ]
        
        let indecision = IndecisionDetector.detect(actions: pingPongActions)
        XCTAssertTrue(indecision.contextPingPongCount >= 2)
        XCTAssertTrue(indecision.state == .hesitating || indecision.state == .paralyzed)
    }
    
    func testCognitiveWarmupGenerator() {
        let now = Date()
        let actions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-1800), // 30 minutes ago
                eventType: .screenContext,
                appName: "Antigravity IDE",
                windowTitle: "Second Brain — AudioObserver.swift",
                element: UIElementMetadata(role: "AXWindow"),
                payload: "error: ScreenCaptureKit stream failed with code 3"
            )
        ]
        let intent = InferredIntent(
            primaryGoal: "Developing Audio Observer",
            activeTask: "Calibrating ScreenCaptureKit audio feed",
            status: .blocked,
            contextResumeHint: "Resume at AudioObserver.swift:L570"
        )
        
        let warmup = CognitiveWarmupGenerator.generate(actions: actions, intent: intent, now: now)
        XCTAssertTrue(warmup.idleDurationMinutes >= 25.0)
        XCTAssertEqual(warmup.targetGoal, "Developing Audio Observer")
        XCTAssertTrue(warmup.lastObstacleOrThought.contains("ScreenCaptureKit"))
        XCTAssertEqual(warmup.immediateNextAction, "Resume at AudioObserver.swift:L570")
    }
    
    func testIntentSynthesizerAndMarkdownBriefing() {
        let now = Date()
        let actions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-60),
                eventType: .textInput,
                appName: "Antigravity IDE",
                windowTitle: "Second Brain — AudioObserver.swift",
                element: UIElementMetadata(role: "AXTextView"),
                payload: "guard let result = await self.transcriber.transcribe(audioSamples: samples) else { return }"
            )
        ]
        
        let intent = IntentSynthesizer.synthesize(actions: actions)
        XCTAssertTrue(intent.primaryGoal.contains("Audio Observer"))
        XCTAssertEqual(intent.status, .inProgress)
        XCTAssertFalse(intent.contextResumeHint.isEmpty)
        
        let profile = CognitiveProfile(
            timestamp: now,
            mood: MoodAssessment(state: .flow, score: 0.95),
            health: HealthAssessment(fatigueLevel: .fresh, continuousSessionMinutes: 45.0, isLateNightWork: false),
            topicConfidences: [TopicConfidence(topic: "Audio Concurrency", confidenceScore: 0.92, hesitationRatio: 0.05, documentationLookupCount: 0, evaluationSummary: "Fluent")],
            intent: intent,
            focus: FocusAssessment(state: .deepFlow, focusScore: 0.95, contextSwitchCount: 1),
            cognitiveLoad: CognitiveLoadAssessment(state: .optimal, loadScore: 0.15)
        )
        
        let briefing = UnderstandingEngine.shared.formatMarkdownBriefing(profile: profile)
        XCTAssertTrue(briefing.contains("Active Purpose"))
        XCTAssertTrue(briefing.contains("Deep Work & Focus"))
        XCTAssertTrue(briefing.contains("Cognitive Load"))
        XCTAssertTrue(briefing.contains("Mood & Emotional Flow"))
        XCTAssertTrue(briefing.contains("Health & Fatigue Status"))
    }
    
    func testCausalEventLinkerErrorToResolution() {
        let now = Date()
        
        let actions = [
            // 1. Trigger: Terminal build error
            ObservedAction(
                timestamp: now.addingTimeInterval(-180),
                eventType: .screenContext,
                appName: "Terminal",
                windowTitle: "zsh",
                element: UIElementMetadata(role: "AXTextArea"),
                payload: "error: ScreenCaptureKit audio stream failed with exit code 1"
            ),
            // 2. Investigation: Searched Safari for docs
            ObservedAction(
                timestamp: now.addingTimeInterval(-120),
                eventType: .screenContext,
                appName: "Safari",
                windowTitle: "Apple Developer Documentation - SCStreamConfiguration",
                element: UIElementMetadata(role: "AXWebArea"),
                payload: "SCStreamConfiguration.capturesAudio developer reference"
            ),
            // 3. Action: Applied code change in IDE
            ObservedAction(
                timestamp: now.addingTimeInterval(-60),
                eventType: .textInput,
                appName: "Xcode",
                windowTitle: "Second Brain — AudioObserver.swift",
                element: UIElementMetadata(role: "AXTextView"),
                payload: "config.capturesAudio = true"
            ),
            // 4. Outcome: Verification succeeded
            ObservedAction(
                timestamp: now,
                eventType: .screenContext,
                appName: "Terminal",
                windowTitle: "swift test",
                element: UIElementMetadata(role: "AXTextArea"),
                payload: "Build complete! (1.20s) All tests passed with success"
            )
        ]
        
        let result = CausalEventLinker.linkEvents(actions: actions)
        XCTAssertFalse(result.chains.isEmpty)
        
        let chain = result.chains[0]
        XCTAssertEqual(chain.type, .debugAndFix)
        XCTAssertTrue(chain.trigger.summary.contains("Terminal"))
        XCTAssertEqual(chain.researchSteps.count, 1)
        XCTAssertEqual(chain.researchSteps[0].appName, "Safari")
        XCTAssertNotNil(chain.actionStep)
        XCTAssertEqual(chain.actionStep?.appName, "Xcode")
        XCTAssertTrue(chain.isResolved)
        XCTAssertTrue(chain.causalExplanation.contains("Triggered by error"))
        
        XCTAssertFalse(result.episodes.isEmpty)
        XCTAssertEqual(result.episodes[0].primaryApps.count, 3) // Terminal, Safari, Xcode
    }
    
    func testCrossModalConversationalFulfillment() {
        let now = Date()
        
        let actions = [
            // 1. Spoken Audio Request in Zoom
            ObservedAction(
                timestamp: now.addingTimeInterval(-90),
                eventType: .audioTranscribed,
                appName: "zoom.us",
                windowTitle: "Weekly Sync",
                element: UIElementMetadata(role: "AudioSpeech", title: "System Audio"),
                payload: "Spoken Speech: \"Could you please check the performance benchmarks for SQLite?\""
            ),
            // 2. Action in Chrome
            ObservedAction(
                timestamp: now.addingTimeInterval(-30),
                eventType: .textInput,
                appName: "Xcode",
                windowTitle: "Second Brain — DataEngineTests.swift",
                element: UIElementMetadata(role: "AXTextView"),
                payload: "testTemporalRingBufferNanosecondBinarySearch"
            ),
            // 3. Outcome
            ObservedAction(
                timestamp: now,
                eventType: .screenContext,
                appName: "Terminal",
                windowTitle: "swift test",
                element: UIElementMetadata(role: "AXTextArea"),
                payload: "passed in 0.003 seconds"
            )
        ]
        
        let result = CausalEventLinker.linkEvents(actions: actions)
        XCTAssertFalse(result.chains.isEmpty)
        let chain = result.chains[0]
        XCTAssertEqual(chain.type, .conversationalFulfillment)
        XCTAssertTrue(chain.isResolved)
    }
}

