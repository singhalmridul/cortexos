import Foundation
import SQLite3
import CortexCore

/// High-performance inverted index search engine powered by SQLite FTS5.
/// Provides sub-millisecond keyword, phrase, and prefix search with BM25 ranking and snippet generation.
public final class FullTextSearchEngine: @unchecked Sendable {
    private let connection: DatabaseConnection
    
    public init(connection: DatabaseConnection) {
        self.connection = connection
    }
    
    /// Executes a BM25 ranked full-text query across audio transcripts, OCR screen text, and window contexts.
    public func search(query: String, limit: Int = 50) -> [SearchResult] {
        let cleanQuery = sanitizeFTSQuery(query)
        let results = executeSearch(cleanQuery: cleanQuery, limit: limit)
        if results.isEmpty && cleanQuery.contains(" ") {
            // Try OR query with content terms if strict AND returned no hits
            let orQuery = sanitizeFTSQuery(query, useOR: true)
            if !orQuery.isEmpty && orQuery != cleanQuery {
                return executeSearch(cleanQuery: orQuery, limit: limit)
            }
        }
        return results
    }
    
    private func executeSearch(cleanQuery: String, limit: Int) -> [SearchResult] {
        let searchSQL = """
        SELECT e.id, e.timestamp_ms, e.event_type, e.app_name, e.window_title,
               e.element_role, e.element_subrole, e.element_title, e.element_value, e.element_id,
               e.coord_x, e.coord_y, e.payload, e.visual_asset_path, e.is_redacted,
               e.context_desc, e.outcome_desc, e.dwell_duration, e.revision_count, e.friction_flag,
               snippet(events_fts, 1, '<b>', '</b>', '...', 15) AS match_snippet,
               bm25(events_fts) AS rank_score
        FROM events_fts f
        JOIN events e ON f.event_id = e.id
        WHERE events_fts MATCH ?
        ORDER BY rank_score ASC
        LIMIT ?;
        """
        
        return connection.perform { db -> [SearchResult] in
            var stmt: OpaquePointer?
            guard sqlite3_prepare_v2(db, searchSQL, -1, &stmt, nil) == SQLITE_OK else {
                return []
            }
            defer { sqlite3_finalize(stmt) }
            
            sqlite3_bind_text(stmt, 1, (cleanQuery as NSString).utf8String, -1, SQLITE_TRANSIENT)
            sqlite3_bind_int(stmt, 2, Int32(limit))
            
            var results: [SearchResult] = []
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let (action, snippet, score) = parseSearchResultRow(stmt) {
                    results.append(SearchResult(action: action, snippet: snippet, rankScore: score))
                }
            }
            return results
        } ?? []
    }
    
    // MARK: - Query Sanitization
    
    private static let stopWords: Set<String> = [
        "what", "did", "said", "say", "to", "me", "with", "whom", "who", "where", "when",
        "why", "how", "in", "at", "on", "from", "the", "a", "an", "is", "was",
        "were", "are", "have", "has", "had", "do", "does", "doing", "done", "i", "you", "he",
        "she", "it", "they", "we", "my", "your", "their", "our", "tell", "about",
        "today", "yesterday", "tonight", "this", "that", "these", "those", "work", "worked",
        "working", "show", "get", "find", "look", "thing", "things", "much", "many", "ever"
    ]
    
    private func normalizeToken(_ token: String) -> String {
        let lower = token.lowercased()
        switch lower {
        case "antigravty", "antigravity", "anti-gravity", "agy":
            return "antigravity"
        case "gmeet", "googlemeet":
            return "meet"
        case "gchrome", "googlechrome", "crome":
            return "chrome"
        case "messags", "imsg", "imessage":
            return "messages"
        default:
            return lower
        }
    }
    
    private func sanitizeFTSQuery(_ raw: String, useOR: Bool = false) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "" }
        
        // If already quoted phrase, keep as-is
        if trimmed.hasPrefix("\"") && trimmed.hasSuffix("\"") && trimmed.count > 2 {
            return trimmed
        }
        
        // Split on any non-alphanumeric characters (spaces, hyphens, underscores, punctuation)
        let rawTokens = trimmed.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            
        // Filter stop words if there are multiple tokens and some non-stop words exist
        let contentTokens = rawTokens.filter { !Self.stopWords.contains($0.lowercased()) }
        let effectiveTokens = contentTokens.isEmpty ? rawTokens : contentTokens
        
        let wildcardTokens = effectiveTokens.map { "\(_normalizeToken($0))*" }
        let joiner = useOR ? " OR " : " "
        return wildcardTokens.joined(separator: joiner)
    }
    
    private func _normalizeToken(_ token: String) -> String {
        return normalizeToken(token)
    }
    
    // MARK: - Row Parsing Helper
    
    private func parseSearchResultRow(_ stmt: OpaquePointer?) -> (ObservedAction, String, Double)? {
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
        
        let snippet = sqlite3_column_text(stmt, 20) != nil ? String(cString: sqlite3_column_text(stmt, 20)) : (payload ?? "")
        let score = sqlite3_column_double(stmt, 21)
        
        let element = UIElementMetadata(
            role: role,
            subrole: subrole,
            title: title,
            value: val,
            identifier: elemId,
            coordinates: CGPoint(x: x, y: y),
            isSecure: false
        )
        
        let action = ObservedAction(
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
        
        return (action, snippet, score)
    }
}
