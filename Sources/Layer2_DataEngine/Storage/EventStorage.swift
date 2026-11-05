import Foundation
import SQLite3
import CortexCore

/// Handles high-performance batch serialization, B-Tree index querying, and hydration
/// of `ObservedAction` models to and from SQLite.
public final class EventStorage: @unchecked Sendable {
    private let connection: DatabaseConnection
    
    public init(connection: DatabaseConnection) {
        self.connection = connection
    }
    
    // MARK: - High-Throughput Batch Insert
    
    public func insertBatch(_ actions: [ObservedAction]) {
        guard !actions.isEmpty else { return }
        
        let insertSQL = """
        INSERT OR IGNORE INTO events (
            id, timestamp_ms, timestamp_iso, event_type, app_name, window_title,
            element_role, element_subrole, element_title, element_value, element_id,
            coord_x, coord_y, payload, visual_asset_path, is_redacted,
            context_desc, outcome_desc, dwell_duration, revision_count, friction_flag
        ) VALUES (
            ?, ?, ?, ?, ?, ?,
            ?, ?, ?, ?, ?,
            ?, ?, ?, ?, ?,
            ?, ?, ?, ?, ?
        );
        """
        
        connection.inTransaction { db in
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil) == SQLITE_OK else {
                return
            }
            defer { sqlite3_finalize(stmt) }
            
            let isoFormatter = ISO8601DateFormatter()
            
            for action in actions {
                sqlite3_reset(stmt)
                sqlite3_clear_bindings(stmt)
                
                let idStr = action.id.uuidString
                let ms = Int64(action.timestamp.timeIntervalSince1970 * 1000.0)
                let isoStr = isoFormatter.string(from: action.timestamp)
                
                sqlite3_bind_text(stmt, 1, (idStr as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_int64(stmt, 2, ms)
                sqlite3_bind_text(stmt, 3, (isoStr as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 4, (action.eventType.rawValue as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 5, (action.appName as NSString).utf8String, -1, SQLITE_TRANSIENT)
                sqlite3_bind_text(stmt, 6, (action.windowTitle as NSString).utf8String, -1, SQLITE_TRANSIENT)
                
                // Element fields
                sqlite3_bind_text(stmt, 7, (action.element.role as NSString).utf8String, -1, SQLITE_TRANSIENT)
                if let subrole = action.element.subrole {
                    sqlite3_bind_text(stmt, 8, (subrole as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 8)
                }
                if let title = action.element.title {
                    sqlite3_bind_text(stmt, 9, (title as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 9)
                }
                if let val = action.element.value {
                    sqlite3_bind_text(stmt, 10, (val as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 10)
                }
                if let elemId = action.element.identifier {
                    sqlite3_bind_text(stmt, 11, (elemId as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 11)
                }
                sqlite3_bind_double(stmt, 12, Double(action.element.coordinates.x))
                sqlite3_bind_double(stmt, 13, Double(action.element.coordinates.y))
                
                // Payload & assets
                if let payload = action.payload {
                    sqlite3_bind_text(stmt, 14, (payload as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 14)
                }
                if let visual = action.visualAssetPath {
                    sqlite3_bind_text(stmt, 15, (visual as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 15)
                }
                sqlite3_bind_int(stmt, 16, action.isRedacted ? 1 : 0)
                
                // Contextual & Deliberation fields
                if let ctx = action.contextDescription {
                    sqlite3_bind_text(stmt, 17, (ctx as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 17)
                }
                if let out = action.outcomeDescription {
                    sqlite3_bind_text(stmt, 18, (out as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 18)
                }
                if let dwell = action.dwellDuration {
                    sqlite3_bind_double(stmt, 19, dwell)
                } else {
                    sqlite3_bind_null(stmt, 19)
                }
                if let rev = action.revisionCount {
                    sqlite3_bind_int(stmt, 20, Int32(rev))
                } else {
                    sqlite3_bind_null(stmt, 20)
                }
                if let friction = action.frictionFlag {
                    sqlite3_bind_text(stmt, 21, (friction as NSString).utf8String, -1, SQLITE_TRANSIENT)
                } else {
                    sqlite3_bind_null(stmt, 21)
                }
                
                sqlite3_step(stmt)
            }
        }
    }
    
    // MARK: - Microsecond Range & Filter Queries
    
    public func fetchTimeRange(from startDate: Date, to endDate: Date, limit: Int = 10000) -> [ObservedAction] {
        let startMs = Int64(startDate.timeIntervalSince1970 * 1000.0)
        let endMs = Int64(endDate.timeIntervalSince1970 * 1000.0)
        
        let querySQL = """
        SELECT id, timestamp_ms, event_type, app_name, window_title,
               element_role, element_subrole, element_title, element_value, element_id,
               coord_x, coord_y, payload, visual_asset_path, is_redacted,
               context_desc, outcome_desc, dwell_duration, revision_count, friction_flag
        FROM events
        WHERE timestamp_ms BETWEEN ? AND ?
        ORDER BY timestamp_ms ASC
        LIMIT ?;
        """
        
        return connection.perform { db -> [ObservedAction] in
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, querySQL, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }
            
            sqlite3_bind_int64(stmt, 1, startMs)
            sqlite3_bind_int64(stmt, 2, endMs)
            sqlite3_bind_int(stmt, 3, Int32(limit))
            
            var results: [ObservedAction] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let action = parseActionRow(stmt) {
                    results.append(action)
                }
            }
            return results
        } ?? []
    }
    
    public func fetchByApp(appName: String, limit: Int = 500) -> [ObservedAction] {
        let querySQL = """
        SELECT id, timestamp_ms, event_type, app_name, window_title,
               element_role, element_subrole, element_title, element_value, element_id,
               coord_x, coord_y, payload, visual_asset_path, is_redacted,
               context_desc, outcome_desc, dwell_duration, revision_count, friction_flag
        FROM events
        WHERE app_name = ?
        ORDER BY timestamp_ms DESC
        LIMIT ?;
        """
        
        return connection.perform { db -> [ObservedAction] in
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, querySQL, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }
            
            sqlite3_bind_text(stmt, 1, (appName as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 2, Int32(limit))
            
            var results: [ObservedAction] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let action = parseActionRow(stmt) {
                    results.append(action)
                }
            }
            return results
        } ?? []
    }
    
    public func fetchByEventType(eventType: EventType, from: Date? = nil, to: Date? = nil, limit: Int = 500) -> [ObservedAction] {
        var querySQL = """
        SELECT id, timestamp_ms, event_type, app_name, window_title,
               element_role, element_subrole, element_title, element_value, element_id,
               coord_x, coord_y, payload, visual_asset_path, is_redacted,
               context_desc, outcome_desc, dwell_duration, revision_count, friction_flag
        FROM events
        WHERE event_type = ?
        """
        if from != nil && to != nil {
            querySQL += " AND timestamp_ms BETWEEN ? AND ?"
        }
        querySQL += " ORDER BY timestamp_ms DESC LIMIT ?;"
        
        return connection.perform { db -> [ObservedAction] in
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, querySQL, -1, &stmt, nil) == SQLITE_OK else { return [] }
            defer { sqlite3_finalize(stmt) }
            
            sqlite3_bind_text(stmt, 1, (eventType.rawValue as NSString).utf8String, -1, SQLITE_TRANSIENT)
            if let f = from, let t = to {
                sqlite3_bind_int64(stmt, 2, Int64(f.timeIntervalSince1970 * 1000.0))
                sqlite3_bind_int64(stmt, 3, Int64(t.timeIntervalSince1970 * 1000.0))
                sqlite3_bind_int(stmt, 4, Int32(limit))
            } else {
                sqlite3_bind_int(stmt, 2, Int32(limit))
            }
            
            var results: [ObservedAction] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let action = parseActionRow(stmt) {
                    results.append(action)
                }
            }
            return results
        } ?? []
    }
    
    // MARK: - Hydration Helper
    
    private func parseActionRow(_ stmt: OpaquePointer?) -> ObservedAction? {
        guard let stmt = stmt else { return nil }
        
        let idStr = String(cString: sqlite3_column_text(stmt, 0))
        guard let id = UUID(uuidString: idStr) else { return nil }
        
        let ms = sqlite3_column_int64(stmt, 1)
        let date = Date(timeIntervalSince1970: Double(ms) / 1000.0)
        
        let typeStr = String(cString: sqlite3_column_text(stmt, 2))
        let eventType = EventType(rawValue: typeStr) ?? .screenContext
        
        let appName = String(cString: sqlite3_column_text(stmt, 3))
        let windowTitle = sqlite3_column_text(stmt, 4) != nil ? String(cString: sqlite3_column_text(stmt, 4)) : ""
        
        let role = sqlite3_column_text(stmt, 5) != nil ? String(cString: sqlite3_column_text(stmt, 5)) : "Unknown"
        let subrole = sqlite3_column_text(stmt, 6) != nil ? String(cString: sqlite3_column_text(stmt, 6)) : nil
        let title = sqlite3_column_text(stmt, 7) != nil ? String(cString: sqlite3_column_text(stmt, 7)) : nil
        let val = sqlite3_column_text(stmt, 8) != nil ? String(cString: sqlite3_column_text(stmt, 8)) : nil
        let elemId = sqlite3_column_text(stmt, 9) != nil ? String(cString: sqlite3_column_text(stmt, 9)) : nil
        let x = sqlite3_column_double(stmt, 10)
        let y = sqlite3_column_double(stmt, 11)
        
        let payload = sqlite3_column_text(stmt, 12) != nil ? String(cString: sqlite3_column_text(stmt, 12)) : nil
        let visual = sqlite3_column_text(stmt, 13) != nil ? String(cString: sqlite3_column_text(stmt, 13)) : nil
        let isRedacted = sqlite3_column_int(stmt, 14) == 1
        
        let ctx = sqlite3_column_text(stmt, 15) != nil ? String(cString: sqlite3_column_text(stmt, 15)) : nil
        let outcome = sqlite3_column_text(stmt, 16) != nil ? String(cString: sqlite3_column_text(stmt, 16)) : nil
        let dwell: Double? = sqlite3_column_type(stmt, 17) != SQLITE_NULL ? sqlite3_column_double(stmt, 17) : nil
        let rev: Int? = sqlite3_column_type(stmt, 18) != SQLITE_NULL ? Int(sqlite3_column_int(stmt, 18)) : nil
        let friction = sqlite3_column_text(stmt, 19) != nil ? String(cString: sqlite3_column_text(stmt, 19)) : nil
        
        let element = UIElementMetadata(
            role: role,
            subrole: subrole,
            title: title,
            value: val,
            identifier: elemId,
            coordinates: CGPoint(x: x, y: y),
            isSecure: false
        )
        
        return ObservedAction(
            id: id,
            timestamp: date,
            eventType: eventType,
            appName: appName,
            windowTitle: windowTitle,
            element: element,
            payload: payload,
            visualAssetPath: visual,
            isRedacted: isRedacted,
            contextDescription: ctx,
            outcomeDescription: outcome,
            dwellDuration: dwell,
            revisionCount: rev,
            frictionFlag: friction
        )
    }
}
