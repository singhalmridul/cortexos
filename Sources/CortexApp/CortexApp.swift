import SwiftUI
import AppKit

@main
struct CortexApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var appState = CortexAppState.shared
    
    var body: some Scene {
        WindowGroup("Cortex OS") {
            ContentShell(state: appState)
                .frame(minWidth: 1080, idealWidth: 1280, minHeight: 720, idealHeight: 860)
                .background(CortexTheme.canvasBackground)
        }
        .windowStyle(.hiddenTitleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            CommandGroup(replacing: .pasteboard) {
                Button("Cut") {
                    NSApp.sendAction(#selector(NSText.cut(_:)), to: nil, from: nil)
                }.keyboardShortcut("x", modifiers: .command)
                Button("Copy") {
                    NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
                }.keyboardShortcut("c", modifiers: .command)
                Button("Paste") {
                    NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil)
                }.keyboardShortcut("v", modifiers: .command)
                Button("Select All") {
                    NSApp.sendAction(#selector(NSText.selectAll(_:)), to: nil, from: nil)
                }.keyboardShortcut("a", modifiers: .command)
            }
        }
        
        MenuBarExtra {
            MenuBarCompanion(state: appState)
        } label: {
            HStack(spacing: 4) {
                if let menuImg = CortexBrandAssets.menuBarIconImage {
                    Image(nsImage: menuImg)
                } else {
                    CortexLogoView(size: 16)
                }
                if appState.profile.meetingDynamics.isMeetingActive {
                    Circle().fill(Color.red).frame(width: 5, height: 5)
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Content Shell

struct ContentShell: View {
    @ObservedObject var state: CortexAppState
    
    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                SidebarView(state: state)
                
                ZStack {
                    CortexTheme.canvasBackground
                        .ignoresSafeArea()
                    
                    Group {
                        switch state.selectedTab {
                        case .now:
                            NowDashboardView(state: state)
                                .id(NavigationTab.now)
                        case .recall:
                            TotalRecallView(state: state)
                                .id(NavigationTab.recall)
                        case .timeline:
                            TimelineView(state: state)
                                .id(NavigationTab.timeline)
                        case .agents:
                            AutomationStudioView(state: state)
                                .id(NavigationTab.agents)
                        case .meetings:
                            MeetingsView(state: state)
                                .id(NavigationTab.meetings)
                        case .journal:
                            CausalJournalView(state: state)
                                .id(NavigationTab.journal)
                        case .insights:
                            ProductivityView(state: state)
                                .id(NavigationTab.insights)
                        case .calendar:
                            CalendarView(state: state)
                                .id(NavigationTab.calendar)
                        case .privacy, .vault:
                            PrivacyVaultView(state: state)
                                .id(NavigationTab.privacy)
                        case .settings:
                            SettingsView(state: state)
                                .id(NavigationTab.settings)
                        }
                    }
                    .padding(.top, 28)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            
            // ── COMMAND HUD OVERLAY (WF 08) ──
            if state.isCommandHUDPresented {
                CommandHUDView(state: state, isPresented: $state.isCommandHUDPresented)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    .zIndex(100)
            }
        }
        .background(
            Group {
                Button("") {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        state.toggleCommandHUD()
                    }
                }
                .keyboardShortcut("k", modifiers: .command)
                .opacity(0)
                
                Button("") {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        state.toggleCommandHUD()
                    }
                }
                .keyboardShortcut(.space, modifiers: [.command, .shift])
                .opacity(0)
            }
        )
    }
}

// MARK: - Menu Bar Companion

struct MenuBarCompanion: View {
    @ObservedObject var state: CortexAppState
    
    var body: some View {
        let focusState = state.profile.focus.state.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
        let minutes = max(1, Int(state.profile.health.continuousSessionMinutes))
        let activeApps = Array(Set(state.recentActions.suffix(10).map { $0.applicationName })).prefix(1).joined()
        let appDisplay = activeApps.isEmpty ? "Xcode" : activeApps
        
        VStack(alignment: .leading, spacing: 12) {
            // Header: Gyrus Mark + State Title + Action
            HStack(alignment: .center, spacing: 10) {
                CortexGyrusMarkView(size: 28, color: CortexTheme.textPrimary)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(focusState)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    Text("\(minutes) min · \(appDisplay) · notifications held")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundColor(CortexTheme.textMuted)
                }
                
                Spacer()
                
                CortexPrimaryButton(title: "Open") {
                    NSApp.activate(ignoringOtherApps: true)
                    for window in NSApp.windows where window.canBecomeMain {
                        window.makeKeyAndOrderFront(nil)
                    }
                }
            }
            
            // 3-Metric Tiles
            HStack(spacing: 8) {
                metricTile(title: "Focus", value: "\(Int(state.profile.focus.focusScore * 100))%")
                metricTile(title: "Saved", value: "\(String(format: "%.1f", state.automationPatterns.reduce(0) { $0 + $1.estimatedMonthlySavingsHours }))h")
                metricTile(title: "Session", value: "\(minutes / 60)h \(minutes % 60)m")
            }
            
            // Resume Point
            if let warmup = state.profile.warmupBriefing {
                VStack(alignment: .leading, spacing: 3) {
                    Text("RESUME POINT")
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .tracking(1.0)
                        .foregroundColor(CortexTheme.textMuted)
                    Text(warmup.immediateNextAction)
                        .font(.system(size: 11, weight: .regular, design: .serif))
                        .foregroundColor(CortexTheme.textPrimary)
                        .lineLimit(2)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CortexTheme.pillBackground.opacity(0.8))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            
            // Cortex Noticed Suggestion
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10))
                    .foregroundColor(CortexTheme.textSecondary)
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("Invoice rows repeated 14x")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    Text("Auto-fill the remaining 12?")
                        .font(.system(size: 9.5))
                        .foregroundColor(CortexTheme.textMuted)
                }
                
                Spacer()
                
                Button("Auto-fill") {
                    state.selectedTab = .agents
                    NSApp.activate(ignoringOtherApps: true)
                    for window in NSApp.windows where window.canBecomeMain {
                        window.makeKeyAndOrderFront(nil)
                    }
                }
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(CortexTheme.deepInk)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .buttonStyle(.plain)
            }
            .padding(8)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 1))
            
            Divider().opacity(0.4)
            
            // Quick Actions List
            VStack(spacing: 5) {
                quickActionRow(icon: "sparkles", title: "Ask Cortex...", shortcut: "⌘⇧ Space") {
                    state.selectedTab = .recall
                    NSApp.activate(ignoringOtherApps: true)
                }
                quickActionRow(icon: "macwindow", title: "Open Cortex", shortcut: "⌘0") {
                    NSApp.activate(ignoringOtherApps: true)
                    for window in NSApp.windows where window.canBecomeMain {
                        window.makeKeyAndOrderFront(nil)
                    }
                }
                quickActionRow(icon: "arrow.triangle.2.circlepath", title: "Sync vault now", shortcut: nil) {
                    state.triggerGitSync()
                }
                quickActionRow(icon: "pause", title: "Pause observing for 1 hour", shortcut: nil) {
                    state.toggleObserver()
                }
            }
            
            Divider().opacity(0.4)
            
            // Footer
            HStack {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 9))
                    Text(state.isSyncing ? "Syncing vault..." : "\(state.redactedItemCount) redacted · Vault synced")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                }
                .foregroundColor(CortexTheme.textMuted)
                
                Spacer()
                
                Text("v2.0")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(CortexTheme.textMuted)
            }
        }
        .padding(14)
        .frame(width: 320)
        .background(Color.white)
    }
    
    private func metricTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundColor(CortexTheme.textMuted)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(CortexTheme.pillBackground.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
    
    private func quickActionRow(icon: String, title: String, shortcut: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundColor(CortexTheme.textSecondary)
                    .frame(width: 16)
                
                Text(title)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                Spacer()
                
                if let shortcut = shortcut {
                    Text(shortcut)
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundColor(CortexTheme.textMuted)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(CortexTheme.pillBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - App Delegate

class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        // Apply official Cortex OS AppIcon from Logo Kit
        if let icon = CortexBrandAssets.appIconImage {
            NSApp.applicationIconImage = icon
            print("✨ [CortexApp] Applied official Cortex OS AppIcon to Dock & App Switcher")
        }
        
        // Enable layer-backed views for smoother animations
        NSApp.windows.forEach { $0.contentView?.wantsLayer = true }
        
        print("🧠 [CortexApp] Second Brain Intelligence Dashboard v2.0 initialized.")
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        for window in sender.windows where window.canBecomeMain {
            window.makeKeyAndOrderFront(self)
            return true
        }
        return true
    }
}
