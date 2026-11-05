import Foundation
import SQLite3

/// Initializes the normalized relational tables, B-Tree indexes, and FTS5 inverted search tables.
public struct Schema {
    public static func initialize(in connection: DatabaseConnection) {
        // 1. Structured events table
        let createEventsTable = """
        CREATE TABLE IF NOT EXISTS events (
            id TEXT PRIMARY KEY,
            timestamp_ms INTEGER NOT NULL,
            timestamp_iso TEXT NOT NULL,
            event_type TEXT NOT NULL,
            app_name TEXT NOT NULL,
            window_title TEXT,
            element_role TEXT,
            element_subrole TEXT,
            element_title TEXT,
            element_value TEXT,
            element_id TEXT,
            coord_x REAL,
            coord_y REAL,
            payload TEXT,
            visual_asset_path TEXT,
            is_redacted INTEGER DEFAULT 0,
            context_desc TEXT,
            outcome_desc TEXT,
            dwell_duration REAL,
            revision_count INTEGER,
            friction_flag TEXT
        );
        """
        connection.execute(sql: createEventsTable)
        
        // 2. High-speed B-Tree Indexes
        let indexes = [
            "CREATE INDEX IF NOT EXISTS idx_events_timestamp ON events(timestamp_ms);",
            "CREATE INDEX IF NOT EXISTS idx_events_app_time ON events(app_name, timestamp_ms);",
            "CREATE INDEX IF NOT EXISTS idx_events_type_time ON events(event_type, timestamp_ms);",
            "CREATE INDEX IF NOT EXISTS idx_events_dwell ON events(dwell_duration) WHERE dwell_duration IS NOT NULL;"
        ]
        for idx in indexes {
            connection.execute(sql: idx)
        }
        
        // 3. FTS5 Full-Text Search Virtual Table with Unicode61 Tokenizer
        let createFTS5 = """
        CREATE VIRTUAL TABLE IF NOT EXISTS events_fts USING fts5(
            event_id UNINDEXED,
            payload,
            app_name,
            window_title,
            context_desc,
            tokenize = 'unicode61'
        );
        """
        connection.execute(sql: createFTS5)
        
        // 4. Synchronization triggers between events and events_fts
        let createTriggerInsert = """
        CREATE TRIGGER IF NOT EXISTS trg_events_fts_insert AFTER INSERT ON events
        BEGIN
            INSERT INTO events_fts(event_id, payload, app_name, window_title, context_desc)
            VALUES (new.id, new.payload, new.app_name, new.window_title, new.context_desc);
        END;
        """
        connection.execute(sql: createTriggerInsert)
        
        let createTriggerDelete = """
        CREATE TRIGGER IF NOT EXISTS trg_events_fts_delete AFTER DELETE ON events
        BEGIN
            DELETE FROM events_fts WHERE event_id = old.id;
        END;
        """
        connection.execute(sql: createTriggerDelete)
    }
}
