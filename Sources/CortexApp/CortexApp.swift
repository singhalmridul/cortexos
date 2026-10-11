import SwiftUI
import AppKit

@main
struct CortexApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        MenuBarExtra {
            MenuBarView()
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "brain.head.profile")
            }
        }
        .menuBarExtraStyle(.window)
    }
}

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure menu bar accessory status (prevents annoying dock icon takeovers)
        NSApp.setActivationPolicy(.accessory)
        
        // Pre-warm the Floating HUD window
        _ = FloatingHUDWindow.shared
        print("🚀 [CortexApp] Native Apple UI launched in macOS Menu Bar.")
        print("💡 Press ⌘ + Shift + Space anywhere to open the Floating Command HUD.")
    }
}
