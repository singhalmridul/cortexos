import SwiftUI
import CortexCore

public struct MenuBarView: View {
    @ObservedObject var state = CortexAppState.shared
    @State private var isPulsing = false
    
    public init() {}
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header with Living Pulse
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.purple.opacity(0.6), Color.indigo.opacity(0.8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 32, height: 32)
                        .scaleEffect(isPulsing ? 1.08 : 0.95)
                        .blur(radius: isPulsing ? 2 : 0)
                        .animation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true), value: isPulsing)
                    
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Cortex OS")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    HStack(spacing: 5) {
                        Circle()
                            .fill(state.isObserving ? Color.green : Color.orange)
                            .frame(width: 6, height: 6)
                        Text(state.isObserving ? "Observing Active" : "Observation Paused")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.gray)
                    }
                }
                
                Spacer()
                
                Button(action: {
                    state.triggerManualSync()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: state.isSyncing ? "arrow.triangle.2.circlepath" : "icloud.and.arrow.up")
                            .rotationEffect(Angle(degrees: state.isSyncing ? 360 : 0))
                            .animation(state.isSyncing ? .linear(duration: 1.0).repeatForever(autoreverses: false) : .default, value: state.isSyncing)
                        Text(state.isSyncing ? "Syncing..." : "Sync")
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(Color.black.opacity(0.2))
            
            Divider().background(Color.white.opacity(0.1))
            
            // Metrics Dashboard
            HStack(spacing: 8) {
                MetricCard(
                    title: "Episodes",
                    value: "\(state.episodesTodayCount)",
                    icon: "doc.text",
                    color: .cyan
                )
                MetricCard(
                    title: "Actions",
                    value: "\(state.actionsTodayCount)",
                    icon: "bolt.fill",
                    color: .purple
                )
                MetricCard(
                    title: "GitHub Sync",
                    value: state.lastSyncDate != nil ? "Synced" : "Active",
                    icon: "checkmark.circle.fill",
                    color: .green
                )
            }
            .padding(12)
            
            Divider().background(Color.white.opacity(0.1))
            
            // Recent Episodes List
            VStack(alignment: .leading, spacing: 8) {
                Text("RECENT WORKFLOWS")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.gray)
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                
                if state.recentEpisodes.isEmpty {
                    Text("No episodes recorded yet today. Click or type to start recording.")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                        .padding(14)
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(state.recentEpisodes.prefix(4)) { ep in
                                EpisodeRow(episode: ep)
                            }
                        }
                        .padding(.horizontal, 10)
                    }
                    .frame(maxHeight: 180)
                }
            }
            
            Divider().background(Color.white.opacity(0.1))
            
            // Footer Quick Actions
            HStack {
                Button(action: {
                    state.openVaultInFinder()
                }) {
                    Label("Open Vault", systemImage: "folder")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundColor(.gray)
                
                Spacer()
                
                Button(action: {
                    FloatingHUDWindow.shared.toggle()
                }) {
                    HStack(spacing: 4) {
                        Text("Command HUD")
                        Text("⌘⇧Space")
                            .font(.system(size: 9, weight: .bold))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.1))
                            .cornerRadius(4)
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.purple.opacity(0.9))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.3))
        }
        .frame(width: 320)
        .background(VisualEffectView(material: .popover, blendingMode: .behindWindow))
        .onAppear {
            isPulsing = true
            state.refreshVaultData()
        }
    }
}

struct MetricCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.gray)
            }
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(Color.white.opacity(0.04))
        .cornerRadius(8)
    }
}

struct EpisodeRow: View {
    let episode: EpisodeItem
    
    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 28, height: 28)
                Image(systemName: "app.fill")
                    .font(.system(size: 13))
                    .foregroundColor(.indigo)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(episode.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text(episode.snippet)
                    .font(.system(size: 10))
                    .foregroundColor(.gray)
                    .lineLimit(1)
            }
            
            Spacer()
            
            Text("\(episode.actionCount) actions")
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.gray.opacity(0.8))
        }
        .padding(6)
        .background(Color.white.opacity(0.03))
        .cornerRadius(8)
    }
}
