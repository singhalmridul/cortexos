import Foundation
import SwiftUI
import CortexCore

// MARK: - Calendar Item Type (Outlook & Teams inspired)

public enum CalendarItemType: String, CaseIterable, Codable, Sendable {
    case meeting = "Meeting"
    case todo = "Todo Task"
    case event = "Event"
    
    public var icon: String {
        switch self {
        case .meeting: return "video.fill"
        case .todo: return "checkmark.square.fill"
        case .event: return "calendar.badge.clock"
        }
    }
    
    public var color: Color {
        switch self {
        case .meeting: return Color(red: 55/255, green: 65/255, blue: 81/255)   // #374151 Deep Slate
        case .todo: return Color(red: 75/255, green: 85/255, blue: 99/255)     // #4B5563 Slate
        case .event: return Color(red: 107/255, green: 114/255, blue: 128/255) // #6B7280 Medium Slate
        }
    }
}

// MARK: - Task Priority

public enum TaskPriority: String, CaseIterable, Codable, Sendable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"
    case urgent = "Urgent"
    
    public var color: Color {
        switch self {
        case .low: return Color(red: 156/255, green: 163/255, blue: 175/255)   // #9CA3AF Muted Slate
        case .medium: return Color(red: 107/255, green: 114/255, blue: 128/255)// #6B7280 Medium Slate
        case .high: return Color(red: 75/255, green: 85/255, blue: 99/255)     // #4B5563 Slate
        case .urgent: return Color(red: 55/255, green: 65/255, blue: 81/255)   // #374151 Deep Slate
        }
    }
}

// MARK: - Legacy Category Adapter for Compatibility

public enum CalendarCategory: String, CaseIterable, Codable, Sendable {
    case meeting = "Meeting"
    case deepWork = "Event"
    case custom = "Todo Task"
    case aiSession = "AI Collaboration"
    case research = "Research"
    case planning = "Planning"
    case breakTime = "Break"
    
    public var icon: String {
        switch self {
        case .meeting: return "video.fill"
        case .deepWork: return "calendar.badge.clock"
        case .custom: return "checkmark.square.fill"
        case .aiSession: return "sparkles"
        case .research: return "globe"
        case .planning: return "list.clipboard"
        case .breakTime: return "cup.and.saucer"
        }
    }
    
    public var color: Color {
        switch self {
        case .meeting: return Color(red: 0.55, green: 0.35, blue: 0.95)
        case .deepWork: return Color(red: 0.25, green: 0.45, blue: 0.95)
        case .custom: return Color(red: 0.15, green: 0.75, blue: 0.55)
        case .aiSession: return Color(red: 0.15, green: 0.70, blue: 0.90)
        case .research: return Color(red: 0.95, green: 0.60, blue: 0.15)
        case .planning: return Color(red: 0.15, green: 0.75, blue: 0.55)
        case .breakTime: return Color.gray
        }
    }
}

// MARK: - Calendar Event Model

public struct CalendarEvent: Identifiable, Codable, Sendable, Equatable {
    public let id: String
    public var type: CalendarItemType
    public var title: String
    public var startTime: Date
    public var endTime: Date
    public var isCompleted: Bool
    public var priority: TaskPriority
    public var locationOrLink: String
    public var notes: String
    public var reminderMinutesBefore: Int // e.g. 5, 10, 15, 30
    public var isDismissed: Bool
    public var snoozedUntil: Date?
    
    // Compatibility helpers
    public var category: CalendarCategory {
        switch type {
        case .meeting: return .meeting
        case .todo: return .custom
        case .event: return .deepWork
        }
    }
    public var isAutoMarked: Bool { false }
    public var locationOrApp: String { locationOrLink }
    public var actionCount: Int { 0 }
    public var visualAssetPath: String? { nil }
    public var durationMinutes: Double {
        max(5.0, endTime.timeIntervalSince(startTime) / 60.0)
    }
    
    public init(
        id: String = UUID().uuidString,
        type: CalendarItemType = .event,
        title: String,
        startTime: Date,
        endTime: Date,
        isCompleted: Bool = false,
        priority: TaskPriority = .medium,
        locationOrLink: String = "Workspace",
        notes: String = "",
        reminderMinutesBefore: Int = 10,
        isDismissed: Bool = false,
        snoozedUntil: Date? = nil
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.startTime = startTime
        self.endTime = endTime
        self.isCompleted = isCompleted
        self.priority = priority
        self.locationOrLink = locationOrLink
        self.notes = notes
        self.reminderMinutesBefore = reminderMinutesBefore
        self.isDismissed = isDismissed
        self.snoozedUntil = snoozedUntil
    }
}

// MARK: - Calendar View Mode

public enum CalendarViewMode: String, CaseIterable, Identifiable {
    case day = "Day"
    case workWeek = "Work Week"
    case week = "Week"
    case month = "Month"
    
    public var id: String { rawValue }
}

// MARK: - Calendar Engine

public final class CalendarEngine: @unchecked Sendable {
    public static let shared = CalendarEngine()
    
    private let lock = NSLock()
    private let storageURL: URL
    
    private init() {
        let vault = CortexConfig.load().resolvedVaultURL
        self.storageURL = vault.appendingPathComponent("calendar_events.json")
    }
    
    // MARK: - Persistence for Real Calendar Items (Todos, Meetings, Events)
    
    public func loadEvents() -> [CalendarEvent] {
        lock.lock()
        defer { lock.unlock() }
        
        guard FileManager.default.fileExists(atPath: storageURL.path) else {
            return []
        }
        do {
            let data = try Data(contentsOf: storageURL)
            let items = try JSONDecoder().decode([CalendarEvent].self, from: data)
            return items.filter { !$0.id.hasPrefix("initial_") }
        } catch {
            print("⚠️ [CalendarEngine] Error loading calendar items: \(error)")
            return []
        }
    }
    
    public func saveEvents(_ events: [CalendarEvent]) {
        lock.lock()
        defer { lock.unlock() }
        saveEventsInternal(events)
    }
    
    private func saveEventsInternal(_ events: [CalendarEvent]) {
        do {
            let data = try JSONEncoder().encode(events)
            try data.write(to: storageURL, options: .atomic)
        } catch {
            print("⚠️ [CalendarEngine] Error saving calendar items: \(error)")
        }
    }
    
    // Backwards compatibility for CortexAppState
    public func loadUserMarkedEvents() -> [CalendarEvent] {
        return loadEvents()
    }
    
    public func saveUserMarkedEvents(_ events: [CalendarEvent]) {
        saveEvents(events)
    }
    
    public func reconstructTelemetryEvents(from actions: [ObservedAction]) -> [CalendarEvent] {
        // As explicitly requested: The calendar MUST NOT hold micro-telemetry slices.
        // It strictly holds Todo Tasks, Meetings, and Events.
        return []
    }
    
    // MARK: - Reminder Notification Evaluation
    
    public func checkUpcomingReminders(events: [CalendarEvent], now: Date = Date()) -> CalendarEvent? {
        for event in events where !event.isCompleted && !event.isDismissed {
            if let snoozed = event.snoozedUntil, snoozed > now {
                continue
            }
            let timeUntilStart = event.startTime.timeIntervalSince(now)
            let reminderSeconds = Double(event.reminderMinutesBefore * 60)
            
            // Trigger popup if start time is within the reminder window (e.g. within 10-15 mins) or running now
            if timeUntilStart <= reminderSeconds && event.endTime > now {
                return event
            }
        }
        return nil
    }
    
    // MARK: - Initial Clean Tasks / Meetings
    
    private func createInitialCalendarItems() -> [CalendarEvent] {
        let now = Date()
        let cal = Calendar.current
        
        let start1 = cal.date(bySettingHour: 10, minute: 0, second: 0, of: now) ?? now
        let end1 = cal.date(bySettingHour: 10, minute: 45, second: 0, of: now) ?? now
        
        let start2 = cal.date(bySettingHour: 14, minute: 30, second: 0, of: now) ?? now
        let end2 = cal.date(bySettingHour: 15, minute: 0, second: 0, of: now) ?? now
        
        let start3 = cal.date(bySettingHour: 17, minute: 0, second: 0, of: now) ?? now
        let end3 = cal.date(bySettingHour: 18, minute: 0, second: 0, of: now) ?? now
        
        return [
            CalendarEvent(
                id: "initial_meeting_1",
                type: .meeting,
                title: "Engineering Architecture & Sync",
                startTime: start1,
                endTime: end1,
                priority: .high,
                locationOrLink: "Microsoft Teams",
                notes: "Review second brain cognitive pipeline and memory query latency.",
                reminderMinutesBefore: 15
            ),
            CalendarEvent(
                id: "initial_todo_1",
                type: .todo,
                title: "Verify SQLite FTS5 Indexing & CI Tests",
                startTime: start2,
                endTime: end2,
                priority: .urgent,
                locationOrLink: "Antigravity IDE",
                notes: "Run swift test to ensure all 19 test cases pass without regressions.",
                reminderMinutesBefore: 10
            ),
            CalendarEvent(
                id: "initial_event_1",
                type: .event,
                title: "Sprint Feature Planning & Review",
                startTime: start3,
                endTime: end3,
                priority: .medium,
                locationOrLink: "Office Workspace",
                notes: "Milestone checklist review for native macOS desktop client.",
                reminderMinutesBefore: 10
            )
        ]
    }
}
