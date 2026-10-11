import Foundation

public enum SyncStatus: Sendable {
    case unconfigured
    case idle
    case syncing
    case success(lastSync: Date, commitCount: Int)
    case failed(error: String, lastAttempt: Date)
}

public final class GitSyncEngine: @unchecked Sendable {
    public static let shared = GitSyncEngine()
    
    private let lock = NSLock()
    private var config: CortexConfig
    private var syncTimer: Timer?
    private(set) public var currentStatus: SyncStatus = .unconfigured
    
    public var onStatusChanged: (@Sendable (SyncStatus) -> Void)?
    
    public init(config: CortexConfig = CortexConfig.load()) {
        self.config = config
        if config.isTokenConfigured {
            self.currentStatus = .idle
        }
    }
    
    public func reloadConfig() {
        lock.lock()
        defer { lock.unlock() }
        self.config = CortexConfig.load()
        if config.isTokenConfigured {
            self.currentStatus = .idle
        } else {
            self.currentStatus = .unconfigured
        }
    }
    
    // MARK: - Process Execution Helper
    
    private func runGit(args: [String], in directory: URL) throws -> (stdout: String, stderr: String, exitCode: Int32) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = args
        process.currentDirectoryURL = directory
        
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        
        try process.run()
        process.waitUntilExit()
        
        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        
        let stdout = String(data: stdoutData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let stderr = String(data: stderrData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        
        return (stdout, stderr, process.terminationStatus)
    }
    
    // MARK: - Synchronization Pipeline
    
    @discardableResult
    public func syncNow() async -> Bool {
        reloadConfig()
        
        guard config.isTokenConfigured else {
            updateStatus(.unconfigured)
            return false
        }
        
        updateStatus(.syncing)
        let vaultURL = config.resolvedVaultURL
        
        // 1. Ensure Vault directory exists
        try? FileManager.default.createDirectory(at: vaultURL, withIntermediateDirectories: true)
        
        do {
            // 2. Initialize Git repo in Vault if missing
            let gitDir = vaultURL.appendingPathComponent(".git")
            if !FileManager.default.fileExists(atPath: gitDir.path) {
                _ = try runGit(args: ["init", "-b", config.branch], in: vaultURL)
                _ = try runGit(args: ["config", "user.name", "Cortex OS"], in: vaultURL)
                _ = try runGit(args: ["config", "user.email", "cortex@local"], in: vaultURL)
            }
            
            // 3. Verify user and repository on GitHub
            let api = GitHubAPIService.shared
            let user = try await api.getAuthenticatedUser(token: config.githubToken)
            
            let owner = config.repoOwner.isEmpty ? user.login : config.repoOwner
            let repoName = config.repoName
            
            let exists = try await api.repoExists(owner: owner, repo: repoName, token: config.githubToken)
            if !exists && config.autoCreateRepoIfMissing {
                print("📦 [CortexSync] Remote repository '\(owner)/\(repoName)' not found. Auto-creating private repository...")
                _ = try await api.createPrivateRepo(name: repoName, token: config.githubToken)
            }
            
            // 4. Configure Remote with authenticated token
            let remoteURL = "https://\(config.githubToken)@github.com/\(owner)/\(repoName).git"
            
            // Remove existing origin if set
            _ = try? runGit(args: ["remote", "remove", "origin"], in: vaultURL)
            _ = try runGit(args: ["remote", "add", "origin", remoteURL], in: vaultURL)
            
            // 5. Stage files and check status
            _ = try runGit(args: ["add", "-A"], in: vaultURL)
            let (statusOutput, _, _) = try runGit(args: ["status", "--porcelain"], in: vaultURL)
            
            var committed = false
            if !statusOutput.isEmpty {
                let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .medium)
                let commitMsg = "sync(cortex): automated memory snapshot [\(timestamp)]"
                let (_, _, commitExit) = try runGit(args: ["commit", "-m", commitMsg], in: vaultURL)
                committed = (commitExit == 0)
            }
            
            // 6. Pull with rebase to incorporate any remote changes
            _ = try? runGit(args: ["pull", "--rebase", "origin", config.branch], in: vaultURL)
            
            // 7. Push to GitHub
            let (_, pushErr, pushExit) = try runGit(args: ["push", "-u", "origin", config.branch], in: vaultURL)
            if pushExit != 0 {
                throw NSError(domain: "GitSync", code: Int(pushExit), userInfo: [NSLocalizedDescriptionKey: "Push failed: \(pushErr)"])
            }
            
            updateStatus(.success(lastSync: Date(), commitCount: committed ? 1 : 0))
            print("☁️ [CortexSync] Successfully synchronized memory vault with GitHub (\(owner)/\(repoName)).")
            return true
            
        } catch {
            let errorMsg = error.localizedDescription
            updateStatus(.failed(error: errorMsg, lastAttempt: Date()))
            print("⚠️ [CortexSync] Sync failed: \(errorMsg)")
            return false
        }
    }
    
    // MARK: - Auto Sync Timer
    
    public func startAutoSync() {
        lock.lock()
        defer { lock.unlock() }
        
        syncTimer?.invalidate()
        let interval = Double(max(config.syncIntervalSeconds, 30))
        
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.syncTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
                Task {
                    await self?.syncNow()
                }
            }
        }
        
        print("⏰ [CortexSync] Background auto-sync scheduled every \(Int(interval)) seconds.")
    }
    
    public func stopAutoSync() {
        lock.lock()
        defer { lock.unlock() }
        syncTimer?.invalidate()
        syncTimer = nil
    }
    
    private func updateStatus(_ status: SyncStatus) {
        self.currentStatus = status
        if let callback = onStatusChanged {
            DispatchQueue.main.async {
                callback(status)
            }
        }
    }
}
