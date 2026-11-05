import Foundation
import CortexCore

/// High-speed Tier-1 In-Memory Ring Buffer that maintains recently captured events
/// in strict timestamp order. Supports O(log N) binary search queries in nanoseconds
/// with zero disk I/O.
public final class TemporalRingBuffer: @unchecked Sendable {
    private var buffer: [ObservedAction] = []
    public let capacity: Int
    private let lock = NSLock()
    
    public init(capacity: Int = 25_000) {
        self.capacity = capacity
        self.buffer.reserveCapacity(capacity)
    }
    
    public func append(_ action: ObservedAction) {
        lock.lock()
        defer { lock.unlock() }
        
        // Ensure ring capacity
        if buffer.count >= capacity {
            buffer.removeFirst(buffer.count - capacity + 1)
        }
        
        // Actions from Layer 1 normally arrive in chronological order.
        // If out-of-order action arrives (rare), binary search for insertion index.
        if let last = buffer.last, action.timestamp < last.timestamp {
            let insertIdx = binarySearchInsertionIndex(for: action.timestamp)
            buffer.insert(action, at: insertIdx)
        } else {
            buffer.append(action)
        }
    }
    
    public func appendBatch(_ actions: [ObservedAction]) {
        for action in actions {
            append(action)
        }
    }
    
    /// Nanosecond O(log N) time-slice range query.
    public func query(from startDate: Date, to endDate: Date) -> [ObservedAction] {
        lock.lock()
        defer { lock.unlock() }
        
        guard !buffer.isEmpty else { return [] }
        guard startDate <= endDate else { return [] }
        
        let startIdx = binarySearchFirstIndex(onOrAfter: startDate)
        guard startIdx < buffer.count else { return [] }
        
        let endIdx = binarySearchLastIndex(onOrBefore: endDate)
        guard endIdx >= startIdx else { return [] }
        
        return Array(buffer[startIdx...endIdx])
    }
    
    /// Queries the most recent events within a sliding window (e.g. last 120 seconds).
    public func recent(duration: TimeInterval) -> [ObservedAction] {
        let now = Date()
        let start = now.addingTimeInterval(-duration)
        return query(from: start, to: now)
    }
    
    /// Returns the N most recent events.
    public func latest(count: Int) -> [ObservedAction] {
        lock.lock()
        defer { lock.unlock() }
        let take = min(count, buffer.count)
        return Array(buffer.suffix(take))
    }
    
    public var count: Int {
        lock.lock()
        defer { lock.unlock() }
        return buffer.count
    }
    
    public func clear() {
        lock.lock()
        defer { lock.unlock() }
        buffer.removeAll(keepingCapacity: true)
    }
    
    // MARK: - Binary Search Helpers (O(log N))
    
    private func binarySearchFirstIndex(onOrAfter targetDate: Date) -> Int {
        var low = 0
        var high = buffer.count
        while low < high {
            let mid = low + (high - low) / 2
            if buffer[mid].timestamp < targetDate {
                low = mid + 1
            } else {
                high = mid
            }
        }
        return low
    }
    
    private func binarySearchLastIndex(onOrBefore targetDate: Date) -> Int {
        var low = 0
        var high = buffer.count - 1
        var result = -1
        while low <= high {
            let mid = low + (high - low) / 2
            if buffer[mid].timestamp <= targetDate {
                result = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return result
    }
    
    private func binarySearchInsertionIndex(for targetDate: Date) -> Int {
        return binarySearchFirstIndex(onOrAfter: targetDate)
    }
}
