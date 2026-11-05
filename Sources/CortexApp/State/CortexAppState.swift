import Foundation
import SwiftUI
import Combine
import CortexCore
import Layer1_ObserverEngine
import Layer2_DataEngine
import Layer3_UnderstandingEngine

public enum NavigationTab: String, CaseIterable, Identifiable {
    case now = "Now"
    case recall = "Recall"
    case timeline = "Timeline"
    case agents = "Agents"
    case meetings = "Meetings"
    case journal = "Journal"
    case insights = "Insights"
    case calendar = "Calendar"
    case privacy = "Privacy"
    case vault = "Vault"
    case settings = "Settings"
    
    public var id: String { rawValue }
    
    public var isSystem: Bool {
        switch self {
        case .privacy, .vault, .settings: return true
        default: return false
        }
    }
    
    public var icon: String {
        switch self {
        case .now: return "circle.inset.filled"
        case .recall: return "magnifyingglass"
        case .timeline: return "clock.arrow.circlepath"
        case .agents: return "sparkles"
        case .meetings: return "mic"
        case .journal: return "link"
        case .insights: return "chart.bar.xaxis"
        case .calendar: return "calendar"
        case .privacy: return "shield.checkerboard"
        case .vault: return "externaldrive"
        case .settings: return "slider.horizontal.3"
        }
    }
    
    public var shortLabel: String {
        return rawValue
    }
    
    public var shortcutKey: KeyEquivalent? {
        switch self {
        case .now: return "1"
        case .recall: return "2"
        case .timeline: return "3"
        case .agents: return "4"
        case .meetings: return "5"
        case .journal: return "6"
        case .insights: return "7"
        case .calendar: return "8"
        case .settings: return "9"
        default: return nil
        }
    }
}

public enum TimeHorizon: String, CaseIterable, Identifiable {
    case today = "Today"
    case thisWeek = "Week"
    case thisMonth = "Month"
    case thisYear = "Year"
    
    public var id: String { rawValue }
    
    public var durationSeconds: TimeInterval {
        switch self {
        case .today: return 24 * 3600
        case .thisWeek: return 7 * 24 * 3600
        case .thisMonth: return 30 * 24 * 3600
        case .thisYear: return 365 * 24 * 3600
        }
    }
}

public struct AccomplishmentItem: Identifiable, Sendable {
    public let id: String
    public let timeStr: String
    public let title: String
    public let appName: String
    public let category: String
    public let impactLevel: String // "High", "Medium", "Operational"
    public let details: String
    public let visualAssetPath: String?
}

public struct MeetingSessionItem: Identifiable, Sendable {
    public let id: String
    public let time: Date
    public let platform: String
    public let title: String
    public let durationMinutes: Double
    public let talkRatio: Double
    public let tone: String
    public let commitments: [CommitmentItem]
    public let summary: String
}

public enum SearchCategory: String, CaseIterable, Identifiable {
    case all = "All"
    case speech = "Speech"
    case screenOCR = "Screen OCR"
    case clipboard = "Clipboard"
    case downloads = "Downloads"
    
    public var id: String { rawValue }
}

@MainActor
public final class CortexAppState: ObservableObject {
    public static let shared = CortexAppState()
    
    @Published public var selectedTab: NavigationTab = .now
    @Published public var timeHorizon: TimeHorizon = .today
    @Published public var userHourlyRate: Double = 65.0
    @Published public var redactedItemCount: Int = 0
    
    // Core Engine Live Profiles
    @Published public var profile: CognitiveProfile
    @Published public var recentActions: [ObservedAction] = []
    @Published public var automationPatterns: [RepeatedTaskPattern] = []
    @Published public var automationReport: AutomationReadinessReport = AutomationReadinessReport(patterns: [])
    @Published public var accomplishments: [AccomplishmentItem] = []
    @Published public var meetingsList: [MeetingSessionItem] = []
    @Published public var causalChains: [CausalChain] = []
    
    // Calendar Engine (Outlook & Teams inspired)
    @Published public var calendarEvents: [CalendarEvent] = []
    @Published public var selectedCalendarDate: Date = Date()
    @Published public var activeUpcomingReminder: CalendarEvent? = nil
    
    // Search Engine & Command HUD (WF 08)
    @Published public var searchQuery: String = ""
    @Published public var searchCategory: SearchCategory = .all
    @Published public var searchResults: [SearchResult] = []
    @Published public var isSearching: Bool = false
    @Published public var isCommandHUDPresented: Bool = false
    @Published public var commandHUDQuery: String = ""
    
    public func toggleCommandHUD(initialQuery: String = "") {
        if !initialQuery.isEmpty {
            commandHUDQuery = initialQuery
        }
        isCommandHUDPresented.toggle()
    }
    
    // Telemetry & Sync States
    @Published public var isObserverRunning: Bool = false
    @Published public var isSyncing: Bool = false
    @Published public var lastSyncDate: Date? = nil
    
    private var updateTimer: Timer?
    private let dataEngine = DataEngine.shared
    private let understandingEngine = UnderstandingEngine.shared
    private let observerEngine = ObserverEngine.shared
    private let gitSync = GitSyncEngine.shared
    
    private var isRefreshing: Bool = false
    
    public init() {
        self.profile = UnderstandingEngine.shared.getLatestProfile()
        self.isObserverRunning = observerEngine.start()
        
        refreshData()
        
        // Relaxed 12s polling interval running completely off the UI thread
        self.updateTimer = Timer.scheduledTimer(withTimeInterval: 12.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshData()
            }
        }
        
        // Check launch arguments for CLI testing & verification
        let args = CommandLine.arguments
        if let tabIdx = args.firstIndex(of: "--tab"), tabIdx + 1 < args.count {
            let tabArg = args[tabIdx + 1].lowercased()
            if tabArg == "recall" {
                self.selectedTab = .recall
            } else if tabArg == "agents" {
                self.selectedTab = .agents
            } else if tabArg == "timeline" {
                self.selectedTab = .timeline
            }
        }
        if let queryIdx = args.firstIndex(of: "--query"), queryIdx + 1 < args.count {
            self.searchQuery = args[queryIdx + 1]
            self.executeSearch()
        }
    }
    
    public func refreshData() {
        guard !isRefreshing else { return }
        isRefreshing = true
        
        let horizon = self.timeHorizon
        let hourlyRate = self.userHourlyRate
        
        Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            
            // 1. Evaluate cognitive profile on background worker
            // Real-time cognitive profile tracks current state using an active 15-minute sliding window
            let newProfile = self.understandingEngine.evaluateCurrentState(windowMinutes: 15.0)
            
            // 2. Query actions from Tier-1 RAM + Tier-2 SQLite
            let duration = horizon.durationSeconds
            let queried = self.dataEngine.queryAPI.queryRecent(duration: min(duration, 86400))
            let actions = queried.isEmpty ? self.dataEngine.queryAPI.queryRecent(duration: 4 * 3600) : queried
            
            // 3. Compute automations & synthesizers off the main thread
            let calendar = Calendar.current
            let uniqueDays = Set(actions.map { calendar.startOfDay(for: $0.timestamp) }).count
            let observedDays = max(1, uniqueDays)
            
            let patterns = AutomationDetector.detectPatterns(actions: actions, hourlyRate: hourlyRate)
            let report = AutomationReadinessReport(patterns: patterns, observationDays: observedDays, hourlyRate: hourlyRate)
            let newAccomplishments = self.synthesizeAccomplishments(from: actions)
            let newMeetings = self.synthesizeMeetings(from: actions, profile: newProfile)
            let newCausal = newProfile.activeCausalChains
            
            // Load real calendar items (Todos, Meetings, Events)
            let allCalendarEvents = CalendarEngine.shared.loadEvents().sorted(by: { $0.startTime < $1.startTime })
            let upcomingReminder = CalendarEngine.shared.checkUpcomingReminders(events: allCalendarEvents)
            
            await MainActor.run {
                // Smoothly update only if meaningful changes happened
                if self.recentActions.count != actions.count || self.recentActions.last?.id != actions.last?.id {
                    self.recentActions = actions
                }
                
                self.profile = newProfile
                self.automationPatterns = patterns
                self.automationReport = report
                self.accomplishments = newAccomplishments
                self.meetingsList = newMeetings
                self.causalChains = newCausal
                self.calendarEvents = allCalendarEvents
                self.activeUpcomingReminder = upcomingReminder
                self.redactedItemCount = actions.filter { $0.isRedacted }.count
                self.isRefreshing = false
            }
        }
    }
    
    // MARK: - Calendar Operations
    
    public func addCalendarEvent(_ event: CalendarEvent) {
        var userEvents = CalendarEngine.shared.loadEvents()
        userEvents.append(event)
        CalendarEngine.shared.saveEvents(userEvents)
        refreshData()
    }
    
    public func updateCalendarEvent(_ event: CalendarEvent) {
        var userEvents = CalendarEngine.shared.loadEvents()
        if let idx = userEvents.firstIndex(where: { $0.id == event.id }) {
            userEvents[idx] = event
            CalendarEngine.shared.saveEvents(userEvents)
            refreshData()
        }
    }
    
    public func deleteCalendarEvent(id: String) {
        var userEvents = CalendarEngine.shared.loadEvents()
        userEvents.removeAll { $0.id == id }
        CalendarEngine.shared.saveEvents(userEvents)
        refreshData()
    }
    
    public func toggleCalendarEventCompletion(id: String) {
        var userEvents = CalendarEngine.shared.loadEvents()
        if let idx = userEvents.firstIndex(where: { $0.id == id }) {
            userEvents[idx].isCompleted.toggle()
            CalendarEngine.shared.saveEvents(userEvents)
            refreshData()
        }
    }
    
    public func dismissReminder(id: String) {
        var userEvents = CalendarEngine.shared.loadEvents()
        if let idx = userEvents.firstIndex(where: { $0.id == id }) {
            userEvents[idx].isDismissed = true
            CalendarEngine.shared.saveEvents(userEvents)
            self.activeUpcomingReminder = nil
            refreshData()
        }
    }
    
    public func snoozeReminder(id: String, minutes: Int = 5) {
        var userEvents = CalendarEngine.shared.loadEvents()
        if let idx = userEvents.firstIndex(where: { $0.id == id }) {
            userEvents[idx].snoozedUntil = Date().addingTimeInterval(Double(minutes * 60))
            CalendarEngine.shared.saveEvents(userEvents)
            self.activeUpcomingReminder = nil
            refreshData()
        }
    }
    
    // MARK: - Search
    
    public func executeSearch() {
        guard !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty else {
            searchResults.removeAll()
            return
        }
        isSearching = true
        let results = dataEngine.queryAPI.search(query: searchQuery, limit: 100)
        
        switch searchCategory {
        case .all:
            self.searchResults = results
        case .speech:
            self.searchResults = results.filter { $0.action.eventType == .audioTranscribed }
        case .screenOCR:
            self.searchResults = results.filter { $0.action.eventType == .onScreenText }
        case .clipboard:
            self.searchResults = results.filter { $0.action.eventType == .clipboardCopy }
        case .downloads:
            self.searchResults = results.filter { $0.action.eventType == .fileDownloaded }
        }
        isSearching = false
    }
    
    // MARK: - Actions
    
    public func toggleObserver() {
        if isObserverRunning {
            observerEngine.stop()
            isObserverRunning = false
        } else {
            isObserverRunning = observerEngine.start()
        }
    }
    
    public func triggerGitSync() {
        guard !isSyncing else { return }
        isSyncing = true
        Task {
            let success = await gitSync.syncNow()
            if success {
                self.lastSyncDate = Date()
            }
            self.isSyncing = false
        }
    }
    
    // MARK: - Synthesizers
    
    nonisolated private func synthesizeAccomplishments(from actions: [ObservedAction]) -> [AccomplishmentItem] {
        var items: [AccomplishmentItem] = []
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"
        
        var seenKeys = Set<String>()
        
        for a in actions.reversed() {
            let app = a.appName
            let window = a.windowTitle
            let payload = a.payload ?? ""
            let timeStr = timeFormatter.string(from: a.timestamp)
            
            // 1. Engineering in IDE / Editor
            let isIDE = app.contains("Antigravity") || app.contains("Xcode") || app.contains("Code") || app.contains("Cursor")
            if isIDE && (a.eventType == .textInput || a.eventType == .screenContext || a.eventType == .mouseClick) {
                let file = window.components(separatedBy: " — ").last ?? window
                let key = "ide_\(file)"
                if !seenKeys.contains(key) && !file.isEmpty && file != "Active Window" {
                    seenKeys.insert(key)
                    items.append(
                        AccomplishmentItem(
                            id: a.id.uuidString,
                            timeStr: timeStr,
                            title: "Engineered & Refactored \(file)",
                            appName: app,
                            category: "Engineering",
                            impactLevel: "High",
                            details: "Active coding and implementation in \(window).",
                            visualAssetPath: a.visualAssetPath
                        )
                    )
                }
            }
            
            // 2. Web Research & Prompt Engineering
            let isBrowser = app.contains("Chrome") || app.contains("Safari") || app.contains("Arc") || app.contains("Google")
            if isBrowser && (a.eventType == .screenContext || a.eventType == .onScreenText) {
                var targetSite = "Web Documentation"
                if payload.contains("chatgpt.com") {
                    targetSite = "ChatGPT Prompt Engineering"
                } else if payload.contains("github.com") {
                    targetSite = "GitHub Code Review"
                } else if let urlStr = payload.components(separatedBy: "URL: ").last, let host = URL(string: urlStr)?.host {
                    targetSite = host
                }
                
                let key = "browser_\(targetSite)"
                if !seenKeys.contains(key) {
                    seenKeys.insert(key)
                    items.append(
                        AccomplishmentItem(
                            id: a.id.uuidString,
                            timeStr: timeStr,
                            title: "Research: \(targetSite)",
                            appName: app,
                            category: "Research",
                            impactLevel: "Medium",
                            details: "Consulted documentation and reference material.",
                            visualAssetPath: a.visualAssetPath
                        )
                    )
                }
            }
            
            // 3. Build / Test Verification
            if payload.lowercased().contains("build complete") || payload.lowercased().contains("passed") {
                let key = "build_pass_\(timeStr)"
                if !seenKeys.contains(key) {
                    seenKeys.insert(key)
                    items.append(
                        AccomplishmentItem(
                            id: a.id.uuidString,
                            timeStr: timeStr,
                            title: "Build & Test Pass",
                            appName: app,
                            category: "QA",
                            impactLevel: "High",
                            details: "All tests passed with zero regressions.",
                            visualAssetPath: a.visualAssetPath
                        )
                    )
                }
            }
            
            // 4. Meeting Speech Transcription
            if a.eventType == .audioTranscribed && payload.count > 30 {
                let key = "speech_\(timeStr)"
                if !seenKeys.contains(key) {
                    seenKeys.insert(key)
                    items.append(
                        AccomplishmentItem(
                            id: a.id.uuidString,
                            timeStr: timeStr,
                            title: "Voice Collaboration",
                            appName: app,
                            category: "Meeting",
                            impactLevel: "Medium",
                            details: String(payload.prefix(90)) + "...",
                            visualAssetPath: a.visualAssetPath
                        )
                    )
                }
            }
            
            if items.count >= 12 { break }
        }
        
        return items
    }
    
    nonisolated private func synthesizeMeetings(from actions: [ObservedAction], profile: CognitiveProfile) -> [MeetingSessionItem] {
        if profile.meetingDynamics.isMeetingActive {
            return [
                MeetingSessionItem(
                    id: "live_meeting",
                    time: Date(),
                    platform: profile.meetingDynamics.meetingPlatform ?? "Voice Call",
                    title: "Active Session",
                    durationMinutes: max(5.0, profile.health.continuousSessionMinutes),
                    talkRatio: profile.meetingDynamics.talkToListenRatio,
                    tone: profile.meetingDynamics.meetingTone,
                    commitments: profile.meetingDynamics.extractedCommitments,
                    summary: "Live session. Commitments are being recorded in real-time."
                )
            ]
        }
        
        let meetingActions = actions.filter { a in
            let (isMeeting, _) = MeetingDynamicsAnalyzer.isVerifiedMeeting(action: a)
            let isUserMic = (a.element.title ?? "").lowercased().contains("microphone") || 
                            (a.element.identifier ?? "").lowercased().contains("microphone")
            return isMeeting || isUserMic
        }
        
        if !meetingActions.isEmpty && !profile.meetingDynamics.extractedCommitments.isEmpty {
            let commitments = profile.meetingDynamics.extractedCommitments
            let app = meetingActions.first?.appName ?? "Voice Session"
            return [
                MeetingSessionItem(
                    id: "session_\(meetingActions.first?.id.uuidString ?? "1")",
                    time: meetingActions.first?.timestamp ?? Date(),
                    platform: app,
                    title: "Recorded Meeting (\(app))",
                    durationMinutes: max(5.0, Double(meetingActions.count) * 0.5),
                    talkRatio: profile.meetingDynamics.talkToListenRatio,
                    tone: profile.meetingDynamics.meetingTone,
                    commitments: commitments,
                    summary: "Captured meeting notes with \(commitments.count) commitments."
                )
            ]
        }
        
        return []
    }
}
