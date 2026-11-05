import Foundation
import CortexCore

/// Central coordinator of Layer 2: Data Sorting, Fast Indexing & Sub-Millisecond Retrieval.
/// Receives high-velocity telemetry from Layer 1, immediately sorts it into the Tier-1
/// in-memory buffer, and batches commits into the Tier-2 SQLite WAL B-Tree & FTS5 engine.
public final class DataEngine: @unchecked Sendable {
    public static let shared = DataEngine()
    
    public let connection: DatabaseConnection
    public let ringBuffer: TemporalRingBuffer
    public let eventStorage: EventStorage
    public let ftsEngine: FullTextSearchEngine
    public let queryAPI: DataQueryAPI
    
    // Batch commit pipeline
    private let lock = NSLock()
    private var pendingBatch: [ObservedAction] = []
    private var flushTimer: Timer?
    private let batchQueue = DispatchQueue(label: "com.cortex.dataengine.batch", qos: .utility)
    private var isRunning = false
    
    public init(customVaultPath: String? = nil) {
        let conn = DatabaseConnection(customPath: customVaultPath)
        Schema.initialize(in: conn)
        
        let ring = TemporalRingBuffer(capacity: 25_000)
        let storage = EventStorage(connection: conn)
        let fts = FullTextSearchEngine(connection: conn)
        let api = DataQueryAPI(ringBuffer: ring, eventStorage: storage, ftsEngine: fts)
        
        self.connection = conn
        self.ringBuffer = ring
        self.eventStorage = storage
        self.ftsEngine = fts
        self.queryAPI = api
        
        startBatchFlushPipeline()
        
        // Auto-index historical markdown vault episodes in background
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            let count = VaultBackfillIndexer.backfill(into: self)
            if count > 0 {
                print("⚡ [DataEngine] Indexed \(count) historical events from Markdown vault into SQLite FTS5.")
            }
        }
    }
    
    // MARK: - Ingestion Pipeline
    
    /// Ingests a new action from Layer 1. Instantly available in Tier-1 RAM for nanosecond queries.
    public func ingest(_ action: ObservedAction) {
        // 1. Immediately insert into Tier-1 In-Memory Ring Buffer (O(1)/O(log N) RAM operation)
        ringBuffer.append(action)
        
        // 2. Buffer for high-throughput batch disk commit
        lock.lock()
        pendingBatch.append(action)
        let shouldFlushImmediately = pendingBatch.count >= 50
        lock.unlock()
        
        if shouldFlushImmediately {
            flushPendingBatch()
        }
    }
    
    public func ingestBatch(_ actions: [ObservedAction]) {
        ringBuffer.appendBatch(actions)
        lock.lock()
        pendingBatch.append(contentsOf: actions)
        let shouldFlushImmediately = pendingBatch.count >= 50
        lock.unlock()
        
        if shouldFlushImmediately {
            flushPendingBatch()
        }
    }
    
    // MARK: - Batch Disk Flush Pipeline
    
    private func startBatchFlushPipeline() {
        lock.lock()
        guard !isRunning else {
            lock.unlock()
            return
        }
        isRunning = true
        lock.unlock()
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.flushTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                self?.flushPendingBatch()
            }
        }
    }
    
    public func flushPendingBatch() {
        lock.lock()
        guard !pendingBatch.isEmpty else {
            lock.unlock()
            return
        }
        let batchToCommit = pendingBatch
        pendingBatch.removeAll(keepingCapacity: true)
        lock.unlock()
        
        batchQueue.async { [weak self] in
            self?.eventStorage.insertBatch(batchToCommit)
        }
    }
    
    public func flushSync() {
        lock.lock()
        guard !pendingBatch.isEmpty else {
            lock.unlock()
            return
        }
        let batchToCommit = pendingBatch
        pendingBatch.removeAll(keepingCapacity: true)
        lock.unlock()
        
        batchQueue.sync { [weak self] in
            self?.eventStorage.insertBatch(batchToCommit)
        }
    }

    
    public func shutdown() {
        lock.lock()
        isRunning = false
        flushTimer?.invalidate()
        flushTimer = nil
        let finalBatch = pendingBatch
        pendingBatch.removeAll()
        lock.unlock()
        
        if !finalBatch.isEmpty {
            eventStorage.insertBatch(finalBatch)
        }
    }
}
