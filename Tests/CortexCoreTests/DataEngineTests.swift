import XCTest
@testable import CortexCore
@testable import Layer2_DataEngine

final class DataEngineTests: XCTestCase {
    
    func testTemporalRingBufferNanosecondBinarySearch() {
        let ring = TemporalRingBuffer(capacity: 1000)
        let baseDate = Date()
        
        // Populate 100 chronologically sorted actions
        for i in 0..<100 {
            let actionDate = baseDate.addingTimeInterval(Double(i))
            let action = ObservedAction(
                timestamp: actionDate,
                eventType: .mouseClick,
                appName: "TestApp",
                windowTitle: "Test Window",
                element: UIElementMetadata(role: "AXButton", title: "Button \(i)"),
                payload: "Action number \(i)"
            )
            ring.append(action)
        }
        
        XCTAssertEqual(ring.count, 100)
        
        // Exact time-slice query using binary search O(log N)
        let queryStart = baseDate.addingTimeInterval(20.0)
        let queryEnd = baseDate.addingTimeInterval(40.0)
        
        let startNano = DispatchTime.now().uptimeNanoseconds
        let results = ring.query(from: queryStart, to: queryEnd)
        let elapsedNano = DispatchTime.now().uptimeNanoseconds - startNano
        
        print("⚡ In-Memory Binary Search took \(elapsedNano) nanoseconds for \(results.count) items.")
        
        XCTAssertEqual(results.count, 21)
        XCTAssertEqual(results.first?.element.title, "Button 20")
        XCTAssertEqual(results.last?.element.title, "Button 40")
    }
    
    func testSQLiteDatabaseBatchInsertAndFTS5Search() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("CortexDataTest_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        
        let dbPath = tempDir.appendingPathComponent("test_data.sqlite").path
        let conn = DatabaseConnection(customPath: dbPath)
        Schema.initialize(in: conn)
        
        let storage = EventStorage(connection: conn)
        let fts = FullTextSearchEngine(connection: conn)
        
        let now = Date()
        
        // Create sample actions including audio transcripts and OCR
        let actions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-30),
                eventType: .audioTranscribed,
                appName: "Google Chrome",
                windowTitle: "Meet - Architecture Discussion",
                element: UIElementMetadata(role: "AudioSpeech", title: "Microphone (User)"),
                payload: "Spoken Speech: \"We need to implement sub-millisecond data indexing for our Second Brain.\""
            ),
            ObservedAction(
                timestamp: now.addingTimeInterval(-20),
                eventType: .onScreenText,
                appName: "Xcode",
                windowTitle: "DataEngine.swift",
                element: UIElementMetadata(role: "ScreenOCR", title: "Apple Vision Engine"),
                payload: "PRAGMA journal_mode = WAL; PRAGMA mmap_size = 2147483648;"
            ),
            ObservedAction(
                timestamp: now.addingTimeInterval(-10),
                eventType: .textInput,
                appName: "Slack",
                windowTitle: "#engineering",
                element: UIElementMetadata(role: "AXTextArea", title: "Message input"),
                payload: "Deployment of Layer 2 DataEngine completed successfully."
            )
        ]
        
        // Batch insert
        storage.insertBatch(actions)
        
        // 1. Test B-Tree time range query
        let fetched = storage.fetchTimeRange(from: now.addingTimeInterval(-60), to: now)
        XCTAssertEqual(fetched.count, 3)
        
        // 2. Test FTS5 BM25 search for "sub-millisecond"
        let searchResults = fts.search(query: "sub-millisecond")
        XCTAssertEqual(searchResults.count, 1)
        XCTAssertTrue(searchResults[0].action.payload?.contains("sub-millisecond") ?? false)
        XCTAssertEqual(searchResults[0].action.eventType, .audioTranscribed)
        
        // 3. Test FTS5 phrase search for "journal_mode"
        let phraseResults = fts.search(query: "journal_mode")
        XCTAssertEqual(phraseResults.count, 1)
        XCTAssertEqual(phraseResults[0].action.appName, "Xcode")
    }
    
    func testUnifiedDataQueryAPI() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("CortexQueryTest_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        
        let dbPath = tempDir.appendingPathComponent("cortex_test.sqlite").path
        let engine = DataEngine(customVaultPath: dbPath)
        
        let now = Date()
        let action = ObservedAction(
            timestamp: now,
            eventType: .audioTranscribed,
            appName: "Zoom",
            windowTitle: "Team Sync",
            element: UIElementMetadata(role: "AudioSpeech", title: "System Audio"),
            payload: "Spoken Speech: \"Let's review the product roadmap for Q4.\""
        )
        
        engine.ingest(action)
        engine.flushSync()
        
        // Query recent
        let recent = engine.queryAPI.queryRecent(duration: 10)
        XCTAssertEqual(recent.count, 1)
        XCTAssertEqual(recent[0].appName, "Zoom")
        
        // Query audio transcripts
        let audioList = engine.queryAPI.queryAudioTranscripts(from: now.addingTimeInterval(-60), to: now.addingTimeInterval(60))
        XCTAssertEqual(audioList.count, 1)
        XCTAssertTrue(audioList[0].payload?.contains("roadmap") ?? false)
    }
    
    func testNaturalLanguageQuestionAnsweringAndStopWordSearch() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("CortexNLTest_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        
        let dbPath = tempDir.appendingPathComponent("test_nl.sqlite").path
        let conn = DatabaseConnection(customPath: dbPath)
        Schema.initialize(in: conn)
        
        let storage = EventStorage(connection: conn)
        let fts = FullTextSearchEngine(connection: conn)
        
        let now = Date()
        let actions = [
            ObservedAction(
                timestamp: now.addingTimeInterval(-40),
                eventType: .onScreenText,
                appName: "Google Chrome",
                windowTitle: "Meet – sux-iomw-byx – Mridul",
                element: UIElementMetadata(role: "ScreenOCR", title: "Apple Vision Engine"),
                payload: "meet.google.com/meet/sux-iomw-byx"
            ),
            ObservedAction(
                timestamp: now.addingTimeInterval(-20),
                eventType: .screenContext,
                appName: "Messages",
                windowTitle: "Simran Agarwal MAC/IPad",
                element: UIElementMetadata(role: "AXApplication", title: "Messages"),
                payload: "Website: Meet (meet.google.com)\nSimran Agarwal\nKya kri cutu"
            )
        ]
        storage.insertBatch(actions)
        
        // Test natural language query with stop words: "with whom did i meet in google meet ?"
        let meetResults = fts.search(query: "with whom did i meet in google meet ?")
        XCTAssertFalse(meetResults.isEmpty, "Should find meet actions despite conversational stop words")
        XCTAssertTrue(meetResults.contains { $0.action.appName == "Google Chrome" || $0.action.appName == "Messages" })
        
        // Test person speech query: "what did simran agarwal said to me ?"
        let speechResults = fts.search(query: "what did simran agarwal said to me ?")
        XCTAssertFalse(speechResults.isEmpty, "Should find Simran Agarwal message despite stop words")
        XCTAssertEqual(speechResults.first?.action.appName, "Messages")
    }
}
