import Foundation
import CortexCore

/// Unified high-speed query interface that seamlessly routes queries
/// between Tier-1 In-Memory Ring Buffer (nanoseconds) and Tier-2 SQLite B-Tree/FTS5 (microseconds).
public final class DataQueryAPI: @unchecked Sendable {
    private let ringBuffer: TemporalRingBuffer
    private let eventStorage: EventStorage
    private let ftsEngine: FullTextSearchEngine
    
    public init(ringBuffer: TemporalRingBuffer, eventStorage: EventStorage, ftsEngine: FullTextSearchEngine) {
        self.ringBuffer = ringBuffer
        self.eventStorage = eventStorage
        self.ftsEngine = ftsEngine
    }
    
    /// Instant sliding-window query (e.g. last 2 minutes, last 1 hour).
    /// Merges authoritative SQLite records with ultra-recent in-memory ring buffer items.
    public func queryRecent(duration: TimeInterval) -> [ObservedAction] {
        let now = Date()
        let start = now.addingTimeInterval(-duration)
        return queryTimeRange(from: start, to: now)
    }
    
    /// Queries an arbitrary historical time slice with microsecond precision.
    public func queryTimeRange(from: Date, to: Date, limit: Int = 10000) -> [ObservedAction] {
        let diskResults = eventStorage.fetchTimeRange(from: from, to: to, limit: limit)
        let ramResults = ringBuffer.query(from: from, to: to)
        
        if diskResults.isEmpty {
            return ramResults
        }
        if ramResults.isEmpty {
            return diskResults
        }
        
        var seen = Set<UUID>()
        var combined: [ObservedAction] = []
        combined.reserveCapacity(diskResults.count + ramResults.count)
        
        for a in diskResults {
            if !seen.contains(a.id) {
                seen.insert(a.id)
                combined.append(a)
            }
        }
        for a in ramResults {
            if !seen.contains(a.id) {
                seen.insert(a.id)
                combined.append(a)
            }
        }
        return combined.sorted(by: { $0.timestamp < $1.timestamp })
    }
    
    /// Sub-millisecond full-text search across transcripts, screen text, and window titles.
    public func search(query: String, limit: Int = 50) -> [SearchResult] {
        return ftsEngine.search(query: query, limit: limit)
    }
    
    /// Retrieves speech audio transcriptions within a given time range.
    public func queryAudioTranscripts(from: Date? = nil, to: Date? = nil, limit: Int = 200) -> [ObservedAction] {
        return eventStorage.fetchByEventType(eventType: .audioTranscribed, from: from, to: to, limit: limit)
    }
    
    /// Retrieves user activities filtered by application.
    public func queryByApp(appName: String, limit: Int = 500) -> [ObservedAction] {
        return eventStorage.fetchByApp(appName: appName, limit: limit)
    }
    
    /// Computes aggregated timeline statistics over a given period.
    public func getTimelineSummary(from: Date, to: Date) -> TimelineSummary {
        let events = queryTimeRange(from: from, to: to, limit: 50000)
        
        var typeCounts: [String: Int] = [:]
        var appCounts: [String: Int] = [:]
        var totalDwell: Double = 0
        var audioCount: Int = 0
        
        for e in events {
            typeCounts[e.eventType.rawValue, default: 0] += 1
            appCounts[e.appName, default: 0] += 1
            if let d = e.dwellDuration {
                totalDwell += d
            }
            if e.eventType == .audioTranscribed {
                audioCount += 1
            }
        }
        
        return TimelineSummary(
            timeRange: from...to,
            totalEvents: events.count,
            eventsByType: typeCounts,
            activeApps: appCounts,
            totalDwellTimeSeconds: totalDwell,
            audioTranscriptsCount: audioCount
        )
    }
}
