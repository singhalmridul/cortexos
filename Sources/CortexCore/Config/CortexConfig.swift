import Foundation

public struct CortexConfig: Codable, Sendable {
    public var githubToken: String
    public var repoOwner: String
    public var repoName: String
    public var branch: String
    public var syncIntervalSeconds: Int
    public var vaultPath: String
    public var autoCreateRepoIfMissing: Bool
    
    enum CodingKeys: String, CodingKey {
        case githubToken = "github_token"
        case repoOwner = "repo_owner"
        case repoName = "repo_name"
        case branch
        case syncIntervalSeconds = "sync_interval_seconds"
        case vaultPath = "vault_path"
        case autoCreateRepoIfMissing = "auto_create_repo_if_missing"
    }
    
    public init(
        githubToken: String = "",
        repoOwner: String = "",
        repoName: String = "cortex-memory-vault",
        branch: String = "main",
        syncIntervalSeconds: Int = 300,
        vaultPath: String = "~/Documents/CortexVault",
        autoCreateRepoIfMissing: Bool = true
    ) {
        self.githubToken = githubToken
        self.repoOwner = repoOwner
        self.repoName = repoName
        self.branch = branch
        self.syncIntervalSeconds = syncIntervalSeconds
        self.vaultPath = vaultPath
        self.autoCreateRepoIfMissing = autoCreateRepoIfMissing
    }
    
    public var isTokenConfigured: Bool {
        return !githubToken.isEmpty &&
               !githubToken.contains("PASTE_") &&
               !githubToken.contains("YOUR_GITHUB_")
    }
    
    public var resolvedVaultURL: URL {
        let expanded = NSString(string: vaultPath).expandingTildeInPath
        return URL(fileURLWithPath: expanded)
    }
    
    /// Loads configuration from candidate paths:
    /// 1. `.cortex_config.json` in current working directory
    /// 2. `~/.cortex/config.json`
    /// 3. Environment variables
    public static func load() -> CortexConfig {
        let fileManager = FileManager.default
        let currentDirConfig = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent(".cortex_config.json")
        let homeConfig = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent(".cortex/config.json")
        
        var config: CortexConfig? = nil
        
        if fileManager.fileExists(atPath: currentDirConfig.path) {
            config = tryDecode(at: currentDirConfig)
        } else if fileManager.fileExists(atPath: homeConfig.path) {
            config = tryDecode(at: homeConfig)
        }
        
        var finalConfig = config ?? CortexConfig()
        
        // Environment variable override
        if let envToken = ProcessInfo.processInfo.environment["CORTEX_GITHUB_TOKEN"] {
            finalConfig.githubToken = envToken
        }
        if let envOwner = ProcessInfo.processInfo.environment["CORTEX_REPO_OWNER"] {
            finalConfig.repoOwner = envOwner
        }
        if let envRepo = ProcessInfo.processInfo.environment["CORTEX_REPO_NAME"] {
            finalConfig.repoName = envRepo
        }
        
        return finalConfig
    }
    
    private static func tryDecode(at url: URL) -> CortexConfig? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        return try? decoder.decode(CortexConfig.self, from: data)
    }
}
