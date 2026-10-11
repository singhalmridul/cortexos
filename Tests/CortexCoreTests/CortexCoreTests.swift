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
}
