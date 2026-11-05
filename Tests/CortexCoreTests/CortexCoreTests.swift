import XCTest
@testable import CortexCore

final class CortexCoreTests: XCTestCase {
    
    func testPrivacyFilterCreditCard() {
        let filter = PrivacyFilter()
        let text = "My card is 4111 2222 3333 4444 please charge"
        let (sanitized, modified) = filter.sanitizeText(text)
        
        XCTAssertTrue(modified)
        XCTAssertFalse(sanitized.contains("4111"))
        XCTAssertTrue(sanitized.contains("[REDACTED_CREDIT_CARD]"))
    }
    
    func testPrivacyFilterAPIKey() {
        let filter = PrivacyFilter()
        let text = "Token: sk-proj-1234567890abcdef1234567890 and ghp_123456789012345678901234567890123456"
        let (sanitized, modified) = filter.sanitizeText(text)
        
        XCTAssertTrue(modified)
        XCTAssertTrue(sanitized.contains("[REDACTED_API_KEY]"))
    }
    
    func testBlacklistedApps() {
        let filter = PrivacyFilter()
        XCTAssertTrue(filter.isAppBlacklisted(bundleId: "com.agilebits.onepassword", appName: "1Password"))
        XCTAssertTrue(filter.isAppBlacklisted(bundleId: "com.bitwarden.desktop", appName: "Bitwarden"))
        XCTAssertFalse(filter.isAppBlacklisted(bundleId: "com.google.Chrome", appName: "Google Chrome"))
    }
    
    func testMarkdownVaultWriterWireframeAndCausalLinking() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("CortexTestVault_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        
        let writer = MarkdownVaultWriter(vaultPath: tempDir.path)
        
        let action1 = ObservedAction(
            eventType: .mouseClick,
            appName: "Safari",
            windowTitle: "GitHub Dashboard",
            element: UIElementMetadata(role: "AXButton", title: "New repository", coordinates: CGPoint(x: 100, y: 200)),
            payload: nil
        )
        writer.appendAction(action1)
        
        let action2 = ObservedAction(
            eventType: .textInput,
            appName: "Safari",
            windowTitle: "Create a new repository",
            element: UIElementMetadata(role: "AXTextField", title: "Repository name"),
            payload: "cortex-core"
        )
        writer.appendAction(action2)
        
        // App switch triggers finalization of first episode and start of second
        let action3 = ObservedAction(
            eventType: .mouseClick,
            appName: "Terminal",
            windowTitle: "zsh",
            element: UIElementMetadata(role: "AXWindow", title: "Terminal"),
            payload: nil
        )
        writer.appendAction(action3)
        
        // Check files created
        let episodesDir = tempDir.appendingPathComponent("episodes")
        let dailyDir = tempDir.appendingPathComponent("daily_digests")
        let appsDir = tempDir.appendingPathComponent("apps")
        
        XCTAssertTrue(FileManager.default.fileExists(atPath: episodesDir.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: dailyDir.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: appsDir.path))
        
        // Verify Safari app hub exists
        let safariHub = appsDir.appendingPathComponent("Safari.md")
        XCTAssertTrue(FileManager.default.fileExists(atPath: safariHub.path))
        let safariContent = try String(contentsOf: safariHub, encoding: .utf8)
        XCTAssertTrue(safariContent.contains("Application Hub: Safari"))
        
        // Verify episode content contains wireframe and causal links
        let dayEnumerator = FileManager.default.enumerator(at: episodesDir, includingPropertiesForKeys: nil)
        var foundEpisode = false
        while let fileURL = dayEnumerator?.nextObject() as? URL {
            if fileURL.pathExtension == "md" {
                foundEpisode = true
                let content = try String(contentsOf: fileURL, encoding: .utf8)
                XCTAssertTrue(content.contains("Navigation Wireframe") || content.contains("Interaction Narrative"))
                if content.contains("Safari") && content.contains("Terminal ➡") {
                    XCTAssertTrue(content.contains("flowchart TD"))
                    XCTAssertTrue(content.contains("Step 1"))
                    XCTAssertTrue(content.contains("Step 2"))
                    XCTAssertTrue(content.contains("Why / Preceding Context"))
                    XCTAssertTrue(content.contains("What Happened After"))
                }
            }
        }
        XCTAssertTrue(foundEpisode)
    }
    
    func testCognitiveTelemetryAndPlaybookGeneration() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("CortexCognitiveTest_\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        
        let writer = MarkdownVaultWriter(vaultPath: tempDir.path)
        
        // 1. Action with cognitive dwell time
        let action1 = ObservedAction(
            eventType: .mouseClick,
            appName: "Xcode",
            windowTitle: "CortexObserver.swift",
            element: UIElementMetadata(role: "AXButton", title: "Build & Run"),
            payload: nil,
            dwellDuration: 14.5
        )
        writer.appendAction(action1)
        
        // 2. Action with revision / backspacing and friction flag
        let action2 = ObservedAction(
            eventType: .textInput,
            appName: "Xcode",
            windowTitle: "CortexObserver.swift",
            element: UIElementMetadata(role: "AXTextView", title: "Source Editor"),
            payload: "guard let status = engine.start() else { return }",
            dwellDuration: 3.2,
            revisionCount: 12,
            frictionFlag: "High Revision (12 backspaces before submit)"
        )
        writer.appendAction(action2)
        
        // 3. Switch app to trigger finalization & playbook compilation
        let action3 = ObservedAction(
            eventType: .mouseClick,
            appName: "Simulator",
            windowTitle: "iPhone 16 Pro",
            element: UIElementMetadata(role: "AXApplication", title: "Simulator"),
            payload: nil
        )
        writer.appendAction(action3)
        
        // Verify playbooks directory exists
        let playbooksDir = tempDir.appendingPathComponent("playbooks")
        XCTAssertTrue(FileManager.default.fileExists(atPath: playbooksDir.path))
        
        // Verify playbook was generated
        let pbEnumerator = FileManager.default.enumerator(at: playbooksDir, includingPropertiesForKeys: nil)
        var foundPlaybook = false
        while let fileURL = pbEnumerator?.nextObject() as? URL {
            if fileURL.pathExtension == "md" {
                foundPlaybook = true
                let content = try String(contentsOf: fileURL, encoding: .utf8)
                XCTAssertTrue(content.contains("Task Decision Playbook"))
                XCTAssertTrue(content.contains("Key Decision Points & Cognitive Deliberations"))
                XCTAssertTrue(content.contains("Deliberation (14.5s)"))
                XCTAssertTrue(content.contains("Revision (12 backspaces)"))
                XCTAssertTrue(content.contains("Behavioral Friction"))
                XCTAssertTrue(content.contains("Cloneable Agent Playbook"))
            }
        }
        XCTAssertTrue(foundPlaybook)
    }
}
