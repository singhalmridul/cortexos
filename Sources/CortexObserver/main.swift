import Foundation
import CoreGraphics
import ApplicationServices
import AppKit

let banner = """
\u{001B}[35m
╔═════════════════════════════════════════════════════════════════╗
║                   CORTEX OS : OBSERVER ENGINE                   ║
║          Always-On Cognitive Cortex High-Density Telemetry       ║
╚═════════════════════════════════════════════════════════════════╝\u{001B}[0m
"""

print(banner)
print("🔍 Checking macOS system permissions...")

if !PermissionManager.isAccessibilityGranted() {
    print("\u{001B}[33m⚠️  ACCESSIBILITY PERMISSION REQUIRED\u{001B}[0m")
    print("   Cortex Observer requires Accessibility privileges to inspect UI elements & input events.")
    print("   Prompting macOS system dialog...")
    
    PermissionManager.requestAccessibility(promptIfNeeded: true)
    
    print("\n👉 Please enable \u{001B}[1mTerminal / CortexObserver\u{001B}[0m in:")
    print("   System Settings ➔ Privacy & Security ➔ Accessibility")
    print("   Then re-run this command.\n")
    exit(1)
}

print("\u{001B}[32m✓ Accessibility Privileges Verified.\u{001B}[0m")

import CortexCore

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

// Start the engine
guard ObserverEngine.shared.start() else {
    print("\u{001B}[31m❌ Failed to initialize event tap.\u{001B}[0m")
    exit(1)
}

print("\u{001B}[36m⚡ Observer is listening to clicks, typing bursts, and scrolls...\u{001B}[0m")
print("📁 Markdown memory stream is writing to: ~/Documents/CortexVault/episodes/")
print("💡 Press Ctrl+C anytime to stop.\n")

// Enter CFRunLoop
CFRunLoopRun()
