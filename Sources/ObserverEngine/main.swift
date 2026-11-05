import Foundation
import CoreGraphics
import ApplicationServices
import AppKit
import Speech
import CortexCore
import Layer1_ObserverEngine
import Layer2_DataEngine
import Layer3_UnderstandingEngine

let banner = """
\u{001B}[35m
╔═════════════════════════════════════════════════════════════════╗
║             CORTEX OS : LAYER 1 - OBSERVER ENGINE               ║
║          Always-On Cognitive Cortex High-Density Telemetry       ║
╚═════════════════════════════════════════════════════════════════╝\u{001B}[0m
"""

print(banner)

if CommandLine.arguments.contains("--request-speech-permissions") {
    print("🔐 Requesting Speech Recognition permission from macOS...")
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    app.activate(ignoringOtherApps: true)
    SFSpeechRecognizer.requestAuthorization { status in
        print("✓ Speech recognition authorization status: \(status.rawValue)")
        exit(0)
    }
    CFRunLoopRun()
}

if CommandLine.arguments.contains("--check-permissions") {
    print("Bundle ID: \(Bundle.main.bundleIdentifier ?? "nil")")
    print("Speech Auth: \(SFSpeechRecognizer.authorizationStatus().rawValue)")
    exit(0)
}

print("🔍 Checking macOS system permissions...")

if !PermissionManager.isAccessibilityGranted() {
    print("\u{001B}[33m⚠️  ACCESSIBILITY PERMISSION REQUIRED\u{001B}[0m")
    print("   Cortex Observer requires Accessibility privileges to inspect UI elements & input events.")
    print("   Prompting macOS system dialog...")
    
    PermissionManager.requestAccessibility(promptIfNeeded: true)
    
    print("\n👉 Please enable \u{001B}[1mTerminal / ObserverEngine\u{001B}[0m in:")
    print("   System Settings ➔ Privacy & Security ➔ Accessibility")
    print("   Then re-run this command.\n")
    exit(1)
}

print("\u{001B}[32m✓ Accessibility Privileges Verified.\u{001B}[0m")

if PermissionManager.isScreenRecordingGranted() {
    print("\u{001B}[32m✓ Screen Recording & System Audio Privileges Verified.\u{001B}[0m")
} else {
    print("\u{001B}[33mℹ️ Screen Recording permission recommended for system audio & visual context.\u{001B}[0m")
}

if PermissionManager.isMicrophoneGranted() {
    print("\u{001B}[32m✓ Microphone Access Verified.\u{001B}[0m")
} else {
    print("\u{001B}[33mℹ️ Microphone permission needed for speech-to-text notes.\u{001B}[0m")
}

// Check for one-off CLI commands
if CommandLine.arguments.contains("--sync-now") {
    print("\u{001B}[36m🔄 Initiating manual GitHub memory synchronization...\u{001B}[0m")
    let syncEngine = GitSyncEngine.shared
    let config = CortexConfig.load()
    if !config.isTokenConfigured {
        print("\u{001B}[31m❌ GitHub Token not configured.\u{001B}[0m")
        print("   Please edit .cortex_config.json with your github_token, repo_owner, and repo_name.")
        exit(1)
    }
    
    let semaphore = DispatchSemaphore(value: 0)
    Task {
        let success = await syncEngine.syncNow()
        if success {
            print("\u{001B}[32m✓ Sync completed successfully!\u{001B}[0m")
            exit(0)
        } else {
            print("\u{001B}[31m❌ Sync failed. Check terminal output above.\u{001B}[0m")
            exit(1)
        }
    }
    semaphore.wait()
}

if let searchIdx = CommandLine.arguments.firstIndex(of: "--search"), searchIdx + 1 < CommandLine.arguments.count {
    let query = CommandLine.arguments[searchIdx + 1]
    print("\u{001B}[36m🔍 Searching Second Brain Index for: \"\(query)\"...\u{001B}[0m")
    let start = DispatchTime.now()
    let results = DataEngine.shared.queryAPI.search(query: query)
    let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000.0
    print("\u{001B}[32m⚡ Found \(results.count) results in \(String(format: "%.2f", elapsed))ms:\u{001B}[0m\n")
    for (i, r) in results.enumerated() {
        let timeStr = DateFormatter.localizedString(from: r.action.timestamp, dateStyle: .short, timeStyle: .medium)
        print("[\(i+1)] [\(timeStr)] [\(r.action.appName)] (\(r.action.eventType.rawValue))")
        print("    \(r.snippet)\n")
    }
    exit(0)
}

if CommandLine.arguments.contains("--reindex") {
    print("\u{001B}[36m🔄 Indexing all historical Markdown episodes into Layer 2 SQLite & FTS5...\u{001B}[0m")
    let start = DispatchTime.now()
    let count = VaultBackfillIndexer.backfill()
    let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000.0
    print("\u{001B}[32m✓ Successfully indexed \(count) historical events in \(String(format: "%.2f", elapsed))ms!\u{001B}[0m")
    exit(0)
}

if CommandLine.arguments.contains("--cognitive-state") || CommandLine.arguments.contains("--state") {
    print("\u{001B}[36m🧠 Synthesizing Layer 3 Cognitive Understanding...\u{001B}[0m\n")
    let profile = UnderstandingEngine.shared.evaluateCurrentState()
    let briefing = UnderstandingEngine.shared.formatMarkdownBriefing(profile: profile)
    print(briefing)
    exit(0)
}

if CommandLine.arguments.contains("--warmup") || CommandLine.arguments.contains("--where-was-i") {
    print("\u{001B}[36m☕ Synthesizing Instant Cognitive Warmup (\"Where Was I?\")...\u{001B}[0m\n")
    let warmup = UnderstandingEngine.shared.generateCognitiveWarmup()
    print("""
    # ☕ Cognitive Warmup: Where You Left Off
    
    - 🎯 **Primary Goal**: \(warmup.targetGoal)
    - ⚡ **Last Friction / Obstacle**: \(warmup.lastObstacleOrThought)
    - 📍 **Immediate Next Action**: \(warmup.immediateNextAction)
    """)
    exit(0)
}


// Handle graceful termination (Ctrl+C / SIGINT / SIGTERM)
signal(SIGINT) { _ in
    print("\n\n🛑 Received interrupt signal. Flushing buffers & exiting cleanly...")
    ObserverEngine.shared.stop()
    exit(0)
}

signal(SIGTERM) { _ in
    print("\n\n🛑 Received terminate signal. Flushing buffers & exiting cleanly...")
    ObserverEngine.shared.stop()
    exit(0)
}

// Start Layer 1 Observer Engine
guard ObserverEngine.shared.start() else {
    print("\u{001B}[31m❌ Failed to initialize event tap.\u{001B}[0m")
    exit(1)
}

print("\u{001B}[36m⚡ Layer 1 Observer Engine is active and streaming telemetry...\u{001B}[0m")
print("📁 Markdown memory stream is writing to: ~/Documents/CortexVault/episodes/")
print("💡 Press Ctrl+C anytime to stop.\n")

// Enter CFRunLoop
CFRunLoopRun()
