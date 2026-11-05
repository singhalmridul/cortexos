import Foundation

public struct CortexConfig: Codable, Sendable {
    public var githubToken: String
    public var repoOwner: String
    public var repoName: String
    public var branch: String
    public var syncIntervalSeconds: Int
    public var vaultPath: String
    public var autoCreateRepoIfMissing: Bool
    public var audioLocale: String?
    public var whisperModel: String?
    public var micTranscriptionMode: String?
    
    enum CodingKeys: String, CodingKey {
        case githubToken = "github_token"
        case repoOwner = "repo_owner"
        case repoName = "repo_name"
        case branch
        case syncIntervalSeconds = "sync_interval_seconds"
        case vaultPath = "vault_path"
        case autoCreateRepoIfMissing = "auto_create_repo_if_missing"
        case audioLocale = "audio_locale"
        case whisperModel = "whisper_model"
        case micTranscriptionMode = "mic_transcription_mode"
    }
    
    public init(
        githubToken: String = "",
        repoOwner: String = "",
        repoName: String = "cortex-memory-vault",
        branch: String = "main",
        syncIntervalSeconds: Int = 300,
        vaultPath: String = "~/Documents/CortexVault",
        autoCreateRepoIfMissing: Bool = true,
        audioLocale: String? = "auto",
        whisperModel: String? = "openai_whisper-base",
        micTranscriptionMode: String? = "when_in_use"
    ) {
        self.githubToken = githubToken
        self.repoOwner = repoOwner
        self.repoName = repoName
        self.branch = branch
        self.syncIntervalSeconds = syncIntervalSeconds
        self.vaultPath = vaultPath
        self.autoCreateRepoIfMissing = autoCreateRepoIfMissing
        self.audioLocale = audioLocale
        self.whisperModel = whisperModel
        self.micTranscriptionMode = micTranscriptionMode
    }
    
    public var resolvedAudioLocale: String {
        return audioLocale ?? "auto"
    }
    
    public var resolvedWhisperModel: String {
        return whisperModel ?? "openai_whisper-base"
    }
    
    public var resolvedMicTranscriptionMode: String {
        return micTranscriptionMode ?? "when_in_use"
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
    
    public func save() {
        let fileManager = FileManager.default
        let homeCortexDir = fileManager.homeDirectoryForCurrentUser.appendingPathComponent(".cortex", isDirectory: true)
        try? fileManager.createDirectory(at: homeCortexDir, withIntermediateDirectories: true)
        let configURL = homeCortexDir.appendingPathComponent("config.json")
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(self) {
            try? data.write(to: configURL, options: .atomic)
        }
    }
    
    private static func tryDecode(at url: URL) -> CortexConfig? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        return try? decoder.decode(CortexConfig.self, from: data)
    }
}
