import Foundation

public struct PrivacyFilter: Sendable {
    public static let shared = PrivacyFilter()
    
    // Blacklisted bundle identifiers and app names
    private let blacklistedApps: Set<String> = [
        "com.agilebits.onepassword",
        "com.agilebits.onepassword7",
        "com.1password.1password",
        "com.bitwarden.desktop",
        "org.keepassxc.keepassxc",
        "com.apple.keychainaccess",
        "com.dashlane.dashlanephone",
        "com.nordpass.macos"
    ]
    
    // Regular expressions for sensitive tokens
    private let creditCardRegex: NSRegularExpression
    private let ssnRegex: NSRegularExpression
    private let apiKeyRegex: NSRegularExpression
    private let bearerTokenRegex: NSRegularExpression
    
    public init() {
        self.creditCardRegex = try! NSRegularExpression(
            pattern: #"\b(?:\d{4}[ -]?){3}\d{4}\b"#,
            options: []
        )
        self.ssnRegex = try! NSRegularExpression(
            pattern: #"\b\d{3}[ -]?\d{2}[ -]?\d{4}\b"#,
            options: []
        )
        self.apiKeyRegex = try! NSRegularExpression(
            pattern: #"(sk-[a-zA-Z0-9_-]{20,}|ghp_[a-zA-Z0-9]{36}|AKIA[0-9A-Z]{16}|xox[baprs]-[a-zA-Z0-9-]+)"#,
            options: []
        )
        self.bearerTokenRegex = try! NSRegularExpression(
            pattern: #"Bearer\s+([a-zA-Z0-9_\-\.]+)"#,
            options: [.caseInsensitive]
        )
    }
    
    /// Checks if the target application is blacklisted (e.g., password manager)
    public func isAppBlacklisted(bundleId: String?, appName: String) -> Bool {
        if let bundleId = bundleId?.lowercased() {
            if blacklistedApps.contains(bundleId) || bundleId.contains("cortex") {
                return true
            }
        }
        let lowerName = appName.lowercased()
        if lowerName.contains("1password") || lowerName.contains("bitwarden") || lowerName.contains("keychain") || lowerName.contains("cortexapp") || lowerName == "cortex" || lowerName == "cortex os" {
            return true
        }
        return false
    }
    
    /// Checks if an element represents a secure password input
    public func isSecureInput(element: UIElementMetadata) -> Bool {
        if element.isSecure { return true }
        if let subrole = element.subrole?.lowercased(), subrole.contains("secure") {
            return true
        }
        if let role = element.role.lowercased() as String?, role.contains("secure") {
            return true
        }
        return false
    }
    
    /// Sanitizes plain text input, masking credit cards, API keys, and sensitive tokens
    public func sanitizeText(_ input: String) -> (sanitized: String, wasModified: Bool) {
        var text = input
        var modified = false
        
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        
        // 1. Credit Cards
        if creditCardRegex.firstMatch(in: text, options: [], range: range) != nil {
            text = creditCardRegex.stringByReplacingMatches(
                in: text, options: [], range: range, withTemplate: "[REDACTED_CREDIT_CARD]"
            )
            modified = true
        }
        
        // 2. SSN
        let range2 = NSRange(text.startIndex..<text.endIndex, in: text)
        if ssnRegex.firstMatch(in: text, options: [], range: range2) != nil {
            text = ssnRegex.stringByReplacingMatches(
                in: text, options: [], range: range2, withTemplate: "[REDACTED_SSN]"
            )
            modified = true
        }
        
        // 3. API Keys
        let range3 = NSRange(text.startIndex..<text.endIndex, in: text)
        if apiKeyRegex.firstMatch(in: text, options: [], range: range3) != nil {
            text = apiKeyRegex.stringByReplacingMatches(
                in: text, options: [], range: range3, withTemplate: "[REDACTED_API_KEY]"
            )
            modified = true
        }
        
        // 4. Bearer Tokens
        let range4 = NSRange(text.startIndex..<text.endIndex, in: text)
        if bearerTokenRegex.firstMatch(in: text, options: [], range: range4) != nil {
            text = bearerTokenRegex.stringByReplacingMatches(
                in: text, options: [], range: range4, withTemplate: "Bearer [REDACTED_TOKEN]"
            )
            modified = true
        }
        
        return (text, modified)
    }
}
