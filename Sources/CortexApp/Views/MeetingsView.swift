import SwiftUI
import Layer3_UnderstandingEngine

public struct MeetingsView: View {
    @ObservedObject var state: CortexAppState
    @State private var completedCommitmentIds: Set<String> = []
    @State private var copiedActionItems = false
    @State private var selectedTab: String = "All"
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // ── Header (WF 04 · Meetings) ──
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Meetings")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundColor(CortexTheme.textPrimary)
                            Text("Real-time transcription, speaker balance, and extracted commitments")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(CortexTheme.textSecondary)
                        }
                        
                        Spacer()
                        
                        if state.profile.meetingDynamics.isMeetingActive {
                            HStack(spacing: 6) {
                                Circle().fill(CortexTheme.coralRed).frame(width: 8, height: 8)
                                Text("LIVE MEETING")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(CortexTheme.coralRed)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(CortexTheme.coralRed.opacity(0.1))
                            .clipShape(Capsule())
                        }
                    }
                }
                
                // ── Live Meeting Banner (if active) ──
                if state.profile.meetingDynamics.isMeetingActive {
                    liveMeetingBanner
                } else {
                    standbyStatusCard
                }
                
                // ── Commitments & Action Items ──
                commitmentsSection
                
                // ── Past Sessions ──
                pastSessionsSection
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .background(CortexTheme.canvasBackground)
    }
    
    // MARK: - Live Meeting Banner
    
    private var liveMeetingBanner: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Circle()
                    .fill(CortexTheme.coralRed)
                    .frame(width: 8, height: 8)
                
                Text(state.profile.meetingDynamics.meetingPlatform ?? "Voice Meeting")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                Spacer()
                
                CortexPill(text: state.profile.meetingDynamics.meetingTone.capitalized, icon: "waveform", tint: CortexTheme.synapseViolet)
            }
            
            // Speaking balance split
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("SPEAKING BALANCE")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .foregroundColor(CortexTheme.textMuted)
                    Spacer()
                    Text("Healthy dialogue balance")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(CortexTheme.emeraldGreen)
                }
                
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(CortexTheme.signalBlue)
                            .frame(width: max(20, geo.size.width * CGFloat(state.profile.meetingDynamics.talkToListenRatio)))
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(CortexTheme.synapseViolet)
                    }
                }
                .frame(height: 10)
                
                HStack {
                    Text("You \(Int(state.profile.meetingDynamics.talkToListenRatio * 100))%")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(CortexTheme.signalBlue)
                    Spacer()
                    Text("Others \(100 - Int(state.profile.meetingDynamics.talkToListenRatio * 100))%")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(CortexTheme.synapseViolet)
                }
            }
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
    
    // MARK: - Standby Card
    
    private var standbyStatusCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "mic.badge.plus")
                .font(.system(size: 22))
                .foregroundColor(CortexTheme.signalBlue)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Meeting Observer Ready")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                Text("Cortex automatically detects Zoom, Google Meet, Microsoft Teams, and Slack Huddles.")
                    .font(.system(size: 11))
                    .foregroundColor(CortexTheme.textSecondary)
            }
            
            Spacer()
        }
        .cortexCard(cornerRadius: 14, padding: 16)
    }
    
    // MARK: - Commitments Section
    
    private var commitmentsSection: some View {
        let allCommitments = state.profile.meetingDynamics.extractedCommitments
        
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "checklist")
                        .foregroundColor(CortexTheme.synapseViolet)
                    Text("EXTRACTED COMMITMENTS & ACTION ITEMS")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(1.0)
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                Spacer()
                
                if !allCommitments.isEmpty {
                    Button {
                        let lines = allCommitments.map { "- \($0.text) (\($0.speaker))" }.joined(separator: "\n")
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(lines, forType: .string)
                        copiedActionItems = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copiedActionItems = false }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: copiedActionItems ? "checkmark" : "doc.on.doc")
                            Text(copiedActionItems ? "Copied!" : "Copy all")
                        }
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.synapseViolet)
                    }
                    .buttonStyle(.plain)
                }
            }
            
            if allCommitments.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 18))
                        .foregroundColor(CortexTheme.emeraldGreen)
                    Text("No pending commitments detected. Any commitments made aloud will be logged here.")
                        .font(.system(size: 11))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                .padding(.vertical, 4)
            } else {
                VStack(spacing: 8) {
                    ForEach(allCommitments) { commitment in
                        commitmentRow(commitment)
                    }
                }
            }
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
    
    private func commitmentRow(_ commitment: CommitmentItem) -> some View {
        let isDone = completedCommitmentIds.contains(commitment.id)
        
        return HStack(alignment: .top, spacing: 10) {
            Button {
                if isDone {
                    completedCommitmentIds.remove(commitment.id)
                } else {
                    completedCommitmentIds.insert(commitment.id)
                }
            } label: {
                Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundColor(isDone ? CortexTheme.emeraldGreen : CortexTheme.textMuted)
                    .padding(.top, 2)
            }
            .buttonStyle(.plain)
            
            VStack(alignment: .leading, spacing: 3) {
                Text(commitment.text)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(isDone ? CortexTheme.textMuted : CortexTheme.textPrimary)
                    .strikethrough(isDone)
                
                HStack(spacing: 8) {
                    Text(commitment.speaker)
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(CortexTheme.signalBlue)
                    
                    Text(commitment.isHighUrgency ? "High Urgency" : "Normal")
                        .font(.system(size: 9))
                        .foregroundColor(CortexTheme.textMuted)
                }
            }
            
            Spacer()
        }
        .padding(10)
        .background(Color(red: 0.98, green: 0.985, blue: 0.99))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
    
    // MARK: - Past Sessions
    
    private var pastSessionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("RECENT SESSIONS")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.0)
                .foregroundColor(CortexTheme.textSecondary)
            
            if state.meetingsList.isEmpty {
                Text("No previous recorded sessions in your local vault.")
                    .font(.system(size: 11))
                    .foregroundColor(CortexTheme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                ForEach(state.meetingsList) { session in
                    sessionCard(session)
                }
            }
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
    
    private func sessionCard(_ session: MeetingSessionItem) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(session.title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                Spacer()
                CortexPill(text: session.platform, tint: CortexTheme.signalBlue)
            }
            
            Text(session.summary)
                .font(.system(size: 11))
                .foregroundColor(CortexTheme.textSecondary)
                .lineLimit(2)
            
            HStack(spacing: 12) {
                Label("\(Int(session.durationMinutes))m", systemImage: "timer")
                Label("You: \(Int(session.talkRatio * 100))%", systemImage: "person.wave.2")
                Label("\(session.commitments.count) actions", systemImage: "checklist")
            }
            .font(.system(size: 10, weight: .medium))
            .foregroundColor(CortexTheme.textMuted)
        }
        .padding(12)
        .background(Color(red: 0.98, green: 0.985, blue: 0.99))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
