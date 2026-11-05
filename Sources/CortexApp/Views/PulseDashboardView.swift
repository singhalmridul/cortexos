import SwiftUI
import CortexCore
import Layer3_UnderstandingEngine

public struct PulseDashboardView: View {
    @ObservedObject var state: CortexAppState
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // ── Header Row ──
                headerRow
                
                // ── Hero: Living Persona + Key Vitals ──
                heroSection
                
                // ── Cognitive Warmup Card ──
                if let warmup = state.profile.warmupBriefing {
                    warmupCard(warmup)
                }
                
                // ── Alerts ──
                if !state.profile.actionableAlerts.isEmpty {
                    alertsSection
                }
                
                // ── Activity Timeline ──
                timelineSection
            }
            .padding(28)
            .padding(.top, 8)
        }
    }
    
    // MARK: - Header
    
    private var headerRow: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Live Pulse")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                Text("\(state.recentActions.count) events captured")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                // Sync button
                Button {
                    state.triggerGitSync()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: state.isSyncing ? "arrow.triangle.2.circlepath" : "checkmark.icloud")
                            .font(.system(size: 10))
                            .rotationEffect(.degrees(state.isSyncing ? 360 : 0))
                            .animation(state.isSyncing ? .linear(duration: 1).repeatForever(autoreverses: false) : .default, value: state.isSyncing)
                        Text(state.isSyncing ? "Syncing…" : "Synced")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.blue.opacity(0.1))
                    .foregroundColor(.blue)
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                
                // Observer status
                Button {
                    state.toggleObserver()
                } label: {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(state.isObserverRunning ? Color.green : Color.red)
                            .frame(width: 6, height: 6)
                        Text(state.isObserverRunning ? "Live" : "Off")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    // MARK: - Hero Section
    
    private var heroSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 16) {
                // Living Emoji — hero sized
                LivingEmojiView(
                    mood: state.profile.mood,
                    focus: state.profile.focus,
                    health: state.profile.health,
                    load: state.profile.cognitiveLoad,
                    meeting: state.profile.meetingDynamics,
                    size: 64,
                    showLabel: true
                )
                
                Spacer()
                
                // Key Metric Pills
                HStack(spacing: 10) {
                    vitalPill(
                        label: "Focus",
                        value: "\(Int(state.profile.focus.focusScore * 100))%",
                        color: .cyan,
                        icon: "brain.head.profile"
                    )
                    
                    vitalPill(
                        label: "Savings",
                        value: "\(String(format: "%.1f", state.automationPatterns.reduce(0) { $0 + $1.estimatedMonthlySavingsHours }))h",
                        color: .green,
                        icon: "bolt.badge.clock"
                    )
                    
                    vitalPill(
                        label: "Energy",
                        value: state.profile.health.fatigueLevel.rawValue.prefix(4).capitalized,
                        color: state.profile.health.fatigueLevel == .exhausted ? .red : .teal,
                        icon: "battery.75percent"
                    )
                }
            }
            
            // Mood Rationale & Behavioral Justification Callout
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "sparkles")
                    .foregroundColor(.yellow)
                    .font(.system(size: 13))
                    .padding(.top, 1)
                
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("WHY YOUR MOOD IS DETECTED THIS WAY")
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundColor(.secondary)
                            .tracking(0.6)
                        
                        Spacer()
                        
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.green)
                                .frame(width: 5, height: 5)
                            Text("LIVE TELEMETRY")
                                .font(.system(size: 8, weight: .bold, design: .rounded))
                                .foregroundColor(.green.opacity(0.9))
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.green.opacity(0.1))
                        .cornerRadius(4)
                    }
                    
                    Text(state.profile.mood.summaryJustification.isEmpty ? "Synthesizing interaction velocity, keystroke revisions, and context shifts..." : state.profile.mood.summaryJustification)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.primary.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.white.opacity(0.04))
            .cornerRadius(10)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.05), Color.white.opacity(0.02)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
    }
    
    private func vitalPill(label: String, value: String, color: Color, icon: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(color)
            
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
            
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
        }
        .frame(width: 80)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(color.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(color.opacity(0.15), lineWidth: 1)
        )
    }
    
    // MARK: - Warmup Card
    
    private func warmupCard(_ warmup: CognitiveWarmupBriefing) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(Color(red: 0.95, green: 0.65, blue: 0.15).opacity(0.15))
                        .frame(width: 24, height: 24)
                    Image(systemName: "arrow.counterclockwise.circle.fill")
                        .foregroundColor(Color(red: 0.95, green: 0.65, blue: 0.15))
                        .font(.system(size: 13))
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text("WHERE YOU LEFT OFF")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundColor(.primary)
                    Text("Your instant cognitive context so you can resume immediately")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Friendly status badge
                Text(warmup.idleDurationMinutes < 2.0 ? "Active Just Now" : "Paused \(Int(warmup.idleDurationMinutes))m ago")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.06))
                    .clipShape(Capsule())
                    .foregroundColor(.secondary)
            }
            
            Divider().opacity(0.12)
            
            // 3 Clear English Sections
            VStack(alignment: .leading, spacing: 9) {
                // 1. What you were working on
                HStack(alignment: .top, spacing: 10) {
                    Text("FOCUS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 0.35, green: 0.65, blue: 1.0))
                        .frame(width: 65, alignment: .leading)
                        .padding(.top, 1)
                    
                    Text(warmup.targetGoal)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.primary)
                }
                
                // 2. Status / Recent obstacle
                HStack(alignment: .top, spacing: 10) {
                    Text("STATUS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(.secondary)
                        .frame(width: 65, alignment: .leading)
                        .padding(.top, 1)
                    
                    Text(warmup.lastObstacleOrThought)
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                // 3. Recommended resume step
                HStack(alignment: .top, spacing: 10) {
                    Text("NEXT STEP")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(Color.green)
                        .frame(width: 65, alignment: .leading)
                        .padding(.top, 1)
                    
                    Text(warmup.immediateNextAction)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.primary.opacity(0.95))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.blue.opacity(0.08), Color.purple.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.blue.opacity(0.15), lineWidth: 1)
        )
    }
    
    // MARK: - Alerts
    
    private var alertsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ALERTS")
                .font(.system(size: 10, weight: .heavy, design: .rounded))
                .foregroundColor(.orange)
            
            ForEach(state.profile.actionableAlerts, id: \.self) { alert in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                        .font(.system(size: 11))
                    Text(alert)
                        .font(.system(size: 12))
                        .foregroundColor(.primary)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.06))
                .cornerRadius(8)
            }
        }
    }
    
    // MARK: - Timeline
    
    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("ACTIVITY TIMELINE")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(state.recentActions.count) events")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary.opacity(0.6))
            }
            
            LazyVStack(spacing: 6) {
                ForEach(state.recentActions.suffix(15).reversed()) { action in
                    timelineRow(action)
                }
            }
        }
    }
    
    private func timelineRow(_ action: ObservedAction) -> some View {
        HStack(alignment: .top, spacing: 10) {
            // Timestamp
            Text(DateFormatter.localizedString(from: action.timestamp, dateStyle: .none, timeStyle: .short))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 44, alignment: .leading)
            
            // Icon
            Image(systemName: iconForEventType(action.eventType))
                .foregroundColor(.blue.opacity(0.7))
                .font(.system(size: 10))
                .frame(width: 16)
            
            // Content
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(action.appName)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                    if let title = action.element.title, !title.isEmpty {
                        Text("·")
                            .foregroundColor(.secondary.opacity(0.5))
                        Text(title)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
                
                if let payload = action.payload, !payload.isEmpty {
                    Text(payload)
                        .font(.system(size: 10))
                        .foregroundColor(.secondary.opacity(0.7))
                        .lineLimit(1)
                }
                
                if let friction = action.frictionFlag {
                    Text(friction)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(.red)
                }
            }
            
            Spacer()
            
            if let dwell = action.dwellDuration, dwell >= 5.0 {
                Text("\(String(format: "%.0f", dwell))s")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(.orange.opacity(0.8))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.03))
        .cornerRadius(8)
    }
    
    private func iconForEventType(_ type: CortexCore.EventType) -> String {
        switch type {
        case .mouseClick, .mouseDoubleClick: return "cursorarrow.click"
        case .mouseRightClick: return "cursorarrow.click.2"
        case .textInput: return "keyboard"
        case .screenContext: return "macwindow"
        case .onScreenText: return "doc.text.viewfinder"
        case .audioTranscribed: return "waveform"
        case .clipboardCopy: return "doc.on.clipboard"
        case .fileDownloaded: return "arrow.down.circle"
        case .systemPresence: return "moon.zzz"
        default: return "circle.fill"
        }
    }
}
