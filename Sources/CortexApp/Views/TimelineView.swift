import SwiftUI
import CortexCore

public struct TimelineView: View {
    @ObservedObject var state: CortexAppState
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                VStack(alignment: .leading, spacing: 3) {
                    Text("Timeline")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    Text("Chronological narrative of your active sessions, tool shifts, and cognitive episodes")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                if state.recentActions.isEmpty {
                    emptyTimeline
                } else {
                    LazyVStack(spacing: 12) {
                        ForEach(state.recentActions.suffix(50).reversed(), id: \.id) { action in
                            actionTimelineCard(action)
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .background(CortexTheme.canvasBackground)
    }
    
    private func actionTimelineCard(_ action: ObservedAction) -> some View {
        HStack(alignment: .top, spacing: 14) {
            // Timestamp column
            VStack(alignment: .trailing, spacing: 2) {
                Text(formatTime(action.timestamp))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(CortexTheme.textPrimary)
                Text(action.eventType.rawValue.replacingOccurrences(of: "_", with: " ").capitalized)
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundColor(CortexTheme.textMuted)
            }
            .frame(width: 70, alignment: .trailing)
            
            // Connecting vertical dot & line
            VStack(spacing: 0) {
                Circle()
                    .fill(CortexTheme.synapseViolet)
                    .frame(width: 8, height: 8)
                Rectangle()
                    .fill(CortexTheme.cardBorder)
                    .frame(width: 1.5)
                    .frame(maxHeight: .infinity)
            }
            .padding(.top, 4)
            
            // Content Card
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(action.applicationName)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    Spacer()
                    if let dwell = action.dwellDuration, dwell > 0 {
                        CortexPill(text: "\(Int(dwell))s dwell", tint: CortexTheme.signalBlue, bgOpacity: 0.1)
                    }
                }
                
                if !action.windowTitle.isEmpty {
                    Text(action.windowTitle)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(CortexTheme.textSecondary)
                        .lineLimit(2)
                }
            }
            .padding(12)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(CortexTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.015), radius: 3, y: 1)
        }
    }
    
    private var emptyTimeline: some View {
        VStack(spacing: 10) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 30))
                .foregroundColor(CortexTheme.textMuted)
            Text("Observer is Warm and Ready")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
            Text("Interactions from your desktop tools, apps, and browsers will stream here chronologically as you work.")
                .font(.system(size: 11))
                .foregroundColor(CortexTheme.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity)
        .cortexCard(cornerRadius: 14, padding: 24)
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm:ss a"
        return formatter.string(from: date)
    }
}
