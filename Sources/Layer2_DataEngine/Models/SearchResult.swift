import Foundation
import CortexCore

/// Represents a high-relevance match result from Layer 2's Full-Text Search (FTS5) or vector index.
public struct SearchResult: Codable, Sendable, Identifiable {
    public var id: UUID { action.id }
    public let action: ObservedAction
    public let snippet: String
    public let rankScore: Double
    public let matchField: String
    
    public init(
        action: ObservedAction,
        snippet: String,
        rankScore: Double = 0.0,
        matchField: String = "payload"
    ) {
        self.action = action
        self.snippet = snippet
        self.rankScore = rankScore
        self.matchField = matchField
    }
}

/// Aggregated statistical summary over a timeline range.
public struct TimelineSummary: Codable, Sendable {
    public let timeRange: ClosedRange<Date>
    public let totalEvents: Int
    public let eventsByType: [String: Int]
    public let activeApps: [String: Int]
    public let totalDwellTimeSeconds: Double
    public let audioTranscriptsCount: Int
    
    public init(
        timeRange: ClosedRange<Date>,
        totalEvents: Int,
        eventsByType: [String: Int],
        activeApps: [String: Int],
        totalDwellTimeSeconds: Double,
        audioTranscriptsCount: Int
    ) {
        self.timeRange = timeRange
        self.totalEvents = totalEvents
        self.eventsByType = eventsByType
        self.activeApps = activeApps
        self.totalDwellTimeSeconds = totalDwellTimeSeconds
        self.audioTranscriptsCount = audioTranscriptsCount
    }
}
