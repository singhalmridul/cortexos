import SwiftUI
import CortexCore

public struct SidebarView: View {
    @ObservedObject var state: CortexAppState
    @State private var hoverTab: NavigationTab? = nil
    @State private var isSearchHovered = false
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    private let sidebarWidth: CGFloat = 240
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // ── Top Drag & Window Control Spacing ──
            Spacer()
                .frame(height: 36)
            
            // ── Brand Header (Wireframe proportion) ──
            HStack(spacing: 11) {
                CortexLogoView(size: 30, color: CortexTheme.textPrimary)
                
                Text("cortex")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.slateHeading)
                    .tracking(-0.4)
                
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
            
            // ── Global Search Trigger ("Ask Cortex... ⌘K") ──
            Button {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    state.toggleCommandHUD()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(CortexTheme.textSecondary)
                    
                    Text("Ask Cortex...")
                        .font(.system(size: 13, weight: .regular, design: .rounded))
                        .foregroundColor(CortexTheme.textSecondary)
                    
                    Spacer()
                    
                    Text("⌘ K")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(CortexTheme.textMuted)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .stroke(CortexTheme.cardBorder, lineWidth: 0.8)
                        )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSearchHovered ? Color(red: 0.94, green: 0.95, blue: 0.97) : Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(CortexTheme.cardBorder, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
            .padding(.bottom, 16)
            .onHover { isSearchHovered = $0 }
            
            // ── Core Navigation Tabs ──
            VStack(spacing: 3) {
                ForEach(NavigationTab.allCases.filter { !$0.isSystem }) { tab in
                    navRow(tab: tab)
                }
            }
            .padding(.horizontal, 12)
            
            // ── System Section ──
            VStack(alignment: .leading, spacing: 3) {
                Text("SYSTEM")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.0)
                    .foregroundColor(CortexTheme.textMuted)
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 4)
                
                ForEach(NavigationTab.allCases.filter { $0.isSystem }) { tab in
                    navRow(tab: tab)
                }
            }
            .padding(.horizontal, 12)
            
            Spacer()
            
            // ── Bottom Live Status Card (Matches WF 01 · Now) ──
            bottomStateCard
                .padding(.horizontal, 14)
                .padding(.bottom, 16)
        }
        .frame(width: sidebarWidth)
        .background(CortexTheme.sidebarBackground)
        .overlay(
            Rectangle()
                .fill(CortexTheme.cardBorder)
                .frame(width: 1),
            alignment: .trailing
        )
    }

    
    // MARK: - Navigation Row
    
    @ViewBuilder
    private func navRow(tab: NavigationTab) -> some View {
        let isActive = state.selectedTab == tab
        let isHovered = hoverTab == tab
        
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                state.selectedTab = tab
            }
        } label: {
            HStack(spacing: 10) {
                if tab == .now {
                    CortexGyrusMarkView(size: 14, color: isActive ? .white : CortexTheme.textSecondary)
                        .frame(width: 18)
                } else {
                    Image(systemName: tab.icon)
                        .font(.system(size: 12, weight: isActive ? .bold : .medium))
                        .frame(width: 18)
                        .foregroundColor(isActive ? .white : CortexTheme.textSecondary)
                }
                
                Text(tab.rawValue)
                    .font(.system(size: 12, weight: isActive ? .semibold : .medium, design: .rounded))
                    .foregroundColor(isActive ? .white : CortexTheme.textPrimary)
                
                Spacer()
                
                // Badges matching wireframe
                if tab == .agents && !state.automationPatterns.isEmpty {
                    Text("\(state.automationPatterns.count)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(isActive ? Color.white.opacity(0.25) : CortexTheme.pillBackground)
                        .foregroundColor(isActive ? .white : CortexTheme.textPrimary)
                        .clipShape(Capsule())
                }
                
                if tab == .meetings && state.profile.meetingDynamics.isMeetingActive {
                    Circle()
                        .fill(CortexTheme.textMuted)
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isActive
                          ? CortexTheme.deepInk
                          : (isHovered ? Color(red: 0.93, green: 0.94, blue: 0.96) : Color.clear)
                    )
            )
        }
        .buttonStyle(.plain)
        .modifier(OptionalKeyboardShortcut(tab.shortcutKey))
        .onHover { hovering in
            hoverTab = hovering ? tab : nil
        }
    }
    
    private struct OptionalKeyboardShortcut: ViewModifier {
        let key: KeyEquivalent?
        
        init(_ key: KeyEquivalent?) {
            self.key = key
        }
        
        func body(content: Content) -> some View {
            if let key = key {
                content.keyboardShortcut(key, modifiers: .command)
            } else {
                content
            }
        }
    }
    
    // MARK: - Bottom State Card
    
    private var bottomStateCard: some View {
        let focusState = state.profile.focus.state.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
        let minutes = max(1, Int(state.profile.health.continuousSessionMinutes))
        
        return HStack(spacing: 9) {
            CortexGyrusMarkView(size: 22, color: CortexTheme.textSecondary)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("\(focusState) · \(minutes)m")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                    .lineLimit(1)
                
                HStack(spacing: 4) {
                    Circle()
                        .fill(state.isObserverRunning ? CortexTheme.deepInk : CortexTheme.textMuted)
                        .frame(width: 5, height: 5)
                    
                    Text("\(state.isObserverRunning ? "Observing" : "Paused") · \(state.redactedItemCount) redacted")
                        .font(.system(size: 9, weight: .medium, design: .rounded))
                        .foregroundColor(CortexTheme.textSecondary)
                        .lineLimit(1)
                }
            }
            
            Spacer()
        }
        .padding(10)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(CortexTheme.cardBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.015), radius: 3, y: 1)
    }
}

