import SwiftUI
import AppKit

public struct FloatingHUDView: View {
    @ObservedObject var state = CortexAppState.shared
    @State private var selectedIndex: Int = 0
    
    public init() {}
    
    public var body: some View {
        VStack(spacing: 0) {
            // Search Input Header
            HStack(spacing: 12) {
                Image(systemName: "sparkle.magnifyingglass")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.purple, .indigo, .cyan],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                
                TextField("Search memory, tasks, links, or workflows...", text: $state.searchQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
                
                if !state.searchQuery.isEmpty {
                    Button(action: {
                        state.searchQuery = ""
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.gray)
                    }
                    .buttonStyle(.plain)
                }
                
                Text("ESC to close")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.gray.opacity(0.6))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.08))
                    .cornerRadius(5)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .background(Color.black.opacity(0.25))
            
            Divider().background(Color.white.opacity(0.12))
            
            // Search Results or Recents
            if state.filteredEpisodes.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "brain")
                        .font(.system(size: 28))
                        .foregroundColor(.gray.opacity(0.4))
                        .padding(.top, 30)
                    Text(state.searchQuery.isEmpty ? "No recorded episodes found yet." : "No matching workflows for \"\(state.searchQuery)\"")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.gray)
                        .padding(.bottom, 30)
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(Array(state.filteredEpisodes.enumerated()), id: \.element.id) { index, ep in
                            HUDCardRow(episode: ep, isSelected: index == selectedIndex)
                                .onTapGesture {
                                    selectedIndex = index
                                    NSWorkspace.shared.open(ep.fileURL)
                                }
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 380)
            }
            
            Divider().background(Color.white.opacity(0.1))
            
            // Bottom Status Pill
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 6, height: 6)
                    Text("Cortex Memory Vault: \(state.episodesTodayCount) episodes today")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.gray)
                }
                
                Spacer()
                
                HStack(spacing: 12) {
                    Button("Open in Obsidian") {
                        state.openVaultInObsidian()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.purple)
                    
                    Button("Sync Vault") {
                        state.triggerManualSync()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.cyan)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.35))
        }
        .frame(width: 640)
        .background(VisualEffectView(material: .hudWindow, blendingMode: .behindWindow))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.2), Color.purple.opacity(0.3), Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.5), radius: 30, x: 0, y: 15)
    }
}

struct HUDCardRow: View {
    let episode: EpisodeItem
    let isSelected: Bool
    
    var body: some View {
        HStack(spacing: 14) {
            // App / Thumbnail Preview
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 44, height: 44)
                
                if let thumb = episode.thumbnailURL,
                   let nsImage = NSImage(contentsOf: thumb) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 44, height: 44)
                        .cornerRadius(8)
                        .clipped()
                } else {
                    Image(systemName: "app.dashed")
                        .font(.system(size: 18))
                        .foregroundColor(.indigo)
                }
            }
            
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(episode.appName)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.indigo.opacity(0.9))
                    
                    Text("•")
                        .font(.system(size: 9))
                        .foregroundColor(.gray)
                    
                    Text(timeAgo(from: episode.timestamp))
                        .font(.system(size: 10))
                        .foregroundColor(.gray)
                    
                    Spacer()
                    
                    Text("\(episode.actionCount) steps")
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.06))
                        .cornerRadius(4)
                        .foregroundColor(.gray.opacity(0.8))
                }
                
                Text(episode.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text(episode.snippet)
                    .font(.system(size: 11))
                    .foregroundColor(.gray.opacity(0.9))
                    .lineLimit(1)
            }
        }
        .padding(10)
        .background(isSelected ? Color.white.opacity(0.12) : Color.white.opacity(0.03))
        .cornerRadius(10)
    }
    
    private func timeAgo(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
