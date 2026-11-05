import Foundation
import SQLite3
import CortexCore

internal let SQLITE_TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// High-performance thread-safe SQLite connection manager with WAL mode,
/// memory-mapped I/O (mmap), and connection tuning for sub-millisecond retrieval.
public final class DatabaseConnection: @unchecked Sendable {
    public let databaseURL: URL
    private var db: OpaquePointer?
    private let queue = DispatchQueue(label: "com.cortex.dataengine.db", qos: .userInitiated)
    
    public init(customPath: String? = nil) {
        if let path = customPath {
            self.databaseURL = URL(fileURLWithPath: path)
        } else {
            let home = FileManager.default.homeDirectoryForCurrentUser
            let dir = home.appendingPathComponent("Documents/CortexVault/indexes", isDirectory: true)
            self.databaseURL = dir.appendingPathComponent("cortex_data.sqlite")
        }
        
        let parentDir = databaseURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)
        
        openDatabase()
        tunePragmas()
    }
    
    deinit {
        if let db = db {
            sqlite3_close_v2(db)
        }
    }
    
    private func openDatabase() {
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        if sqlite3_open_v2(databaseURL.path, &db, flags, nil) != SQLITE_OK {
            let errmsg = String(cString: sqlite3_errmsg(db))
            print("⚠️ [DatabaseConnection] Failed to open SQLite database at \(databaseURL.path): \(errmsg)")
        }
    }
    
    private func tunePragmas() {
        // High-concurrency, non-blocking WAL mode with 2GB memory-mapped I/O
        execute(sql: "PRAGMA journal_mode = WAL;")
        execute(sql: "PRAGMA synchronous = NORMAL;")
        execute(sql: "PRAGMA mmap_size = 2147483648;") // 2 GB
        execute(sql: "PRAGMA cache_size = -64000;")     // 64 MB cache
        execute(sql: "PRAGMA temp_store = MEMORY;")
        execute(sql: "PRAGMA busy_timeout = 5000;")     // 5000 ms retry on busy
    }
    
    public func execute(sql: String) {
        queue.sync {
            guard let db = self.db else { return }
            var errmsg: UnsafeMutablePointer<CChar>? = nil
            if sqlite3_exec(db, sql, nil, nil, &errmsg) != SQLITE_OK {
                if let msg = errmsg {
                    let text = String(cString: msg)
                    print("⚠️ [DatabaseConnection] SQLite exec error: \(text) in query: \(sql)")
                    sqlite3_free(errmsg)
                }
            }
        }
    }
    
    public func inTransaction<T>(_ block: (OpaquePointer) throws -> T) rethrows -> T? {
        return try queue.sync { () -> T? in
            guard let db = self.db else { return nil }
            sqlite3_exec(db, "BEGIN TRANSACTION;", nil, nil, nil)
            do {
                let result = try block(db)
                sqlite3_exec(db, "COMMIT;", nil, nil, nil)
                return result
            } catch {
                sqlite3_exec(db, "ROLLBACK;", nil, nil, nil)
                throw error
            }
        }
    }
    
    public func perform<T>(_ block: (OpaquePointer) throws -> T) rethrows -> T? {
        return try queue.sync { () -> T? in
            guard let db = self.db else { return nil }
            return try block(db)
        }
    }
}
