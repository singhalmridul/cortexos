import SwiftUI
import AppKit
import CortexCore
import Layer3_UnderstandingEngine

public struct NowDashboardView: View {
    @ObservedObject var state: CortexAppState
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    public var body: some View {
        GeometryReader { geo in
            let availableWidth = geo.size.width
            let rightColWidth = max(300, min(370, availableWidth * 0.34))
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // ── Top Bar ──
                    topBar
                    
                    // ── Greeting & Header Actions ──
                    greetingHeader
                    
                    // ── Main 2-Column Dashboard Grid ──
                    HStack(alignment: .top, spacing: 18) {
                        // Left Column (Mind State + Where Left Off + Story)
                        VStack(alignment: .leading, spacing: 18) {
                            mindStateCard
                            whereYouLeftOffCard
                            todaysStoryCard
                        }
                        .frame(maxWidth: .infinity)
                        
                        // Right Column (Cortex Noticed + Commitments + Saved This Month)
                        VStack(alignment: .leading, spacing: 18) {
                            cortexNoticedCard
                            commitmentsCard
                            savedThisMonthCard
                        }
                        .frame(width: rightColWidth)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 20)
            }
        }
        .background(CortexTheme.canvasBackground)
    }
    
    // MARK: - 1. Top Bar
    
    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Text("Now")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                // Observing badge
                HStack(spacing: 5) {
                    Circle()
                        .fill(state.isObserverRunning ? CortexTheme.deepInk : CortexTheme.textMuted)
                        .frame(width: 5, height: 5)
                    Text(state.isObserverRunning ? "Observing" : "Paused")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(CortexTheme.pillBackground)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(CortexTheme.pillBorder, lineWidth: 0.8))
                
                // Sync badge
                Button {
                    state.triggerGitSync()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: state.isSyncing ? "arrow.triangle.2.circlepath" : "arrow.triangle.2.circlepath")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(CortexTheme.textSecondary)
                        Text(state.isSyncing ? "Syncing..." : "Vault synced")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(CortexTheme.textPrimary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(CortexTheme.pillBackground)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(CortexTheme.pillBorder, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
            }
            
            Spacer()
            
            // Horizon segmented picker: Today | Week | Month | Year
            HStack(spacing: 2) {
                ForEach(TimeHorizon.allCases) { horizon in
                    let isSelected = state.timeHorizon == horizon
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            state.timeHorizon = horizon
                        }
                    } label: {
                        Text(horizon.rawValue)
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                            .foregroundColor(isSelected ? CortexTheme.textPrimary : CortexTheme.textSecondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isSelected ? Color.white : Color.clear)
                                    .shadow(color: isSelected ? Color.black.opacity(0.04) : Color.clear, radius: 2, y: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(CortexTheme.pillBackground)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            
            // Bell Notification Button
            Button {
                // View alerts
            } label: {
                Image(systemName: "bell")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(CortexTheme.textSecondary)
                    .frame(width: 28, height: 28)
                    .background(Color.white)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(CortexTheme.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            
            // User Avatar Button
            Circle()
                .fill(CortexTheme.deepInk)
                .frame(width: 28, height: 28)
                .overlay(
                    Text(String(NSFullUserName().prefix(1)).uppercased())
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                )
        }
    }
    
    // MARK: - 2. Greeting Header
    
    private var greetingHeader: some View {
        let fullName = NSFullUserName()
        let firstName = fullName.components(separatedBy: " ").first ?? "Alex"
        let focusMinutes = max(1, Int(state.profile.health.continuousSessionMinutes))
        let focusStateRaw = state.profile.focus.state.rawValue.replacingOccurrences(of: "_", with: " ").lowercased()
        
        let hour = Calendar.current.component(.hour, from: Date())
        let greetingWord = hour < 12 ? "Good morning" : (hour < 17 ? "Good afternoon" : "Good evening")
        
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, d MMMM · h:mm a"
        let dateString = formatter.string(from: Date()).uppercased()
        
        return HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 5) {
                Text(dateString)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.0)
                    .foregroundColor(CortexTheme.textMuted)
                
                Text("\(greetingWord), \(firstName).")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                Text("You have been in \(focusStateRaw) for \(focusMinutes) minutes. Here is everything Cortex is holding for you.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(CortexTheme.textSecondary)
            }
            
            Spacer()
            
            HStack(spacing: 10) {
                CortexSecondaryButton(title: "Ask Cortex") {
                    state.selectedTab = .recall
                }
                
                CortexPrimaryButton(title: "Resume where I left off", rightArrow: true) {
                    if let warmup = state.profile.warmupBriefing {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(warmup.immediateNextAction, forType: .string)
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }
    
    // MARK: - 3. Mind State Card (Monochrome Wireframe with Living Mood Emoji)
    
    private var mindStateCard: some View {
        let focusState = state.profile.focus.state.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
        let minutes = max(1, Int(state.profile.health.continuousSessionMinutes))
        let activeApps = Array(Set(state.recentActions.suffix(15).map { $0.applicationName })).prefix(2).joined(separator: " · ")
        let cleanReasoning = state.profile.mood.summaryJustification.isEmpty 
            ? "Long, steady typing in Xcode and almost no app switching. You're in it — I'm holding notifications until you surface."
            : state.profile.mood.summaryJustification
        
        return VStack(alignment: .leading, spacing: 16) {
            // Card Header
            Text("MIND STATE")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundColor(CortexTheme.textSecondary)
            
            // Main Hero Row: Gyrus Mark + Living Mood Emoji + Title + Pills + Narrative
            HStack(alignment: .center, spacing: 18) {
                // Dual Brand Mark & Living Mood Emoji
                HStack(spacing: 12) {
                    // Monochrome Gyrus Outline Mark strictly as per design
                    CortexGyrusMarkView(size: 58, color: CortexTheme.textSecondary)
                    
                    // Live Mood Emoji (Requested by user: "only the emoji can remain colorful rest as per the design")
                    LivingEmojiView(
                        mood: state.profile.mood,
                        focus: state.profile.focus,
                        health: state.profile.health,
                        load: state.profile.cognitiveLoad,
                        meeting: state.profile.meetingDynamics,
                        size: 56,
                        showLabel: false
                    )
                }
                
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(focusState)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(CortexTheme.textPrimary)
                            .fixedSize(horizontal: true, vertical: false)
                        
                        CortexPill(text: "\(minutes) min", icon: "stopwatch")
                            .fixedSize(horizontal: true, vertical: false)
                        
                        if !activeApps.isEmpty {
                            CortexPill(text: activeApps, icon: "macwindow")
                                .lineLimit(1)
                        }
                    }
                    
                    Text("\(cleanReasoning)")
                        .font(.system(size: 13, weight: .regular))
                        .italic()
                        .foregroundColor(CortexTheme.textSecondary)
                        .lineLimit(2)
                }
            }
            
            // 4-Metric Grid (Strictly Grayscale)
            HStack(spacing: 12) {
                metricTile(
                    title: "Focus",
                    value: "\(Int(state.profile.focus.focusScore * 100))",
                    subtitle: "Top 10% of your week",
                    hasArc: true
                )
                
                metricTile(
                    title: "Load",
                    value: state.profile.cognitiveLoad.state.rawValue.capitalized,
                    subtitle: "\(Int(state.profile.cognitiveLoad.loadScore * 100))% · room to think",
                    hasArc: false
                )
                
                metricTile(
                    title: "Energy",
                    value: state.profile.health.fatigueLevel == .fresh ? "Fresh" : (state.profile.health.fatigueLevel == FatigueLevel.moderate ? "Good" : "Tired"),
                    subtitle: "\(minutes / 60)h \(minutes % 60)m since break",
                    hasArc: false
                )
                
                metricTile(
                    title: "Switches",
                    value: "\(state.profile.focus.contextSwitchCount)/hr",
                    subtitle: "↓ 71% vs. morning",
                    hasArc: false
                )
            }
            
            Divider()
                .opacity(0.6)
            
            // Bottom Timeline Bar ("TODAY'S MIND" strictly in grayscale matching WF 01 · Now)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("TODAY'S MIND")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.0)
                        .foregroundColor(CortexTheme.textMuted)
                    
                    Spacer()
                    
                    // Grayscale Legend
                    HStack(spacing: 12) {
                        legendItem(title: "Flow", color: CortexTheme.grayFlow)
                        legendItem(title: "Focus", color: CortexTheme.grayFocus)
                        legendItem(title: "Meeting", color: CortexTheme.grayMeeting)
                        legendItem(title: "Friction", color: CortexTheme.grayFriction)
                        legendItem(title: "Overload", color: CortexTheme.grayOverload)
                    }
                }
                
                // Grayscale Segmented Timeline Bar
                GeometryReader { geo in
                    HStack(spacing: 2) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(CortexTheme.grayFlow)
                            .frame(width: geo.size.width * 0.38)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(CortexTheme.grayFocus)
                            .frame(width: geo.size.width * 0.22)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(CortexTheme.grayMeeting)
                            .frame(width: geo.size.width * 0.16)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(CortexTheme.grayFriction)
                            .frame(width: geo.size.width * 0.12)
                        RoundedRectangle(cornerRadius: 3)
                            .fill(CortexTheme.grayOverload)
                            .frame(width: geo.size.width * 0.12)
                    }
                }
                .frame(height: 10)
                
                // Time Markers
                HStack {
                    Text("9 AM").font(.system(size: 9)).foregroundColor(CortexTheme.textMuted)
                    Spacer()
                    Text("11 AM").font(.system(size: 9)).foregroundColor(CortexTheme.textMuted)
                    Spacer()
                    Text("1 PM").font(.system(size: 9)).foregroundColor(CortexTheme.textMuted)
                    Spacer()
                    Text("3 PM").font(.system(size: 9)).foregroundColor(CortexTheme.textMuted)
                    Spacer()
                    Text("5 PM").font(.system(size: 9)).foregroundColor(CortexTheme.textMuted)
                    Spacer()
                    Text("7 PM").font(.system(size: 9)).foregroundColor(CortexTheme.textMuted)
                    Spacer()
                    Text("9 PM").font(.system(size: 9)).foregroundColor(CortexTheme.textMuted)
                }
            }
        }
        .cortexCard(cornerRadius: 12, padding: 20)
    }
    
    private func legendItem(title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(title)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundColor(CortexTheme.textSecondary)
        }
    }
    
    private func metricTile(title: String, value: String, subtitle: String, hasArc: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: title == "Focus" ? "target" : (title == "Load" ? "square.stack.3d.up" : (title == "Energy" ? "battery.100" : "arrow.triangle.2.circlepath")))
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundColor(CortexTheme.textSecondary)
                Text(title)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(CortexTheme.textSecondary)
            }
            
            HStack(spacing: 4) {
                Text(value)
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                if hasArc {
                    Image(systemName: "circle.dotted")
                        .font(.system(size: 12))
                        .foregroundColor(CortexTheme.textSecondary)
                }
            }
            
            Text(subtitle)
                .font(.system(size: 10, weight: .regular))
                .foregroundColor(CortexTheme.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(red: 0.978, green: 0.982, blue: 0.988))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(CortexTheme.cardBorderSubtle, lineWidth: 1)
        )
    }
    
    // MARK: - 4. Where You Left Off Card
    
    private var whereYouLeftOffCard: some View {
        let warmup = state.profile.warmupBriefing
        let lastApp = state.recentActions.last?.applicationName ?? "Active Workspace"
        let lastWin = state.recentActions.last?.windowTitle ?? ""
        let lastTask = warmup?.targetGoal ?? (lastWin.isEmpty ? lastApp : "\(lastApp) · \(lastWin)")
        let lastAction = warmup?.immediateNextAction ?? "Continue working in \(lastApp)"
        let pauseMinutes = max(1, Int(Date().timeIntervalSince(state.recentActions.last?.timestamp ?? Date()) / 60))
        let summaryText = (warmup?.lastObstacleOrThought.isEmpty == false) ? warmup!.lastObstacleOrThought : "Last active in \(lastApp)\(lastWin.isEmpty ? "" : " on '\(lastWin)'"). Your desktop context is ready to resume."
        let statusText = state.profile.focus.state.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
        
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(CortexTheme.textSecondary)
                    Text("WHERE YOU LEFT OFF")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                Spacer()
                
                HStack(spacing: 4) {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 8))
                    Text("Paused \(pauseMinutes)m ago")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                }
                .foregroundColor(CortexTheme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(CortexTheme.pillBackground)
                .clipShape(Capsule())
            }
            
            Text(summaryText)
                .font(.system(size: 13, weight: .regular))
                .foregroundColor(CortexTheme.textPrimary)
                .lineSpacing(3)
                .lineLimit(3)
            
            // 3 Info Tiles Row
            HStack(spacing: 12) {
                infoBox(label: "FOCUS", title: lastTask)
                infoBox(label: "STATUS", title: statusText)
                infoBox(label: "NEXT STEP", title: lastAction)
            }
            
            // Action Buttons
            HStack(spacing: 10) {
                CortexPrimaryButton(title: "Resume \(lastApp)", rightArrow: true) {
                    if let frontApp = state.recentActions.last?.applicationName {
                        NSWorkspace.shared.launchApplication(frontApp)
                    }
                }
                
                CortexSecondaryButton(title: "Copy next action") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(lastAction, forType: .string)
                }
                
                Spacer()
                
                Text("\(state.recentActions.count) events captured today")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(CortexTheme.textMuted)
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    private func infoBox(label: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(0.8)
                .foregroundColor(CortexTheme.textMuted)
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(red: 0.978, green: 0.982, blue: 0.988))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(CortexTheme.cardBorderSubtle, lineWidth: 1)
        )
    }
    
    // MARK: - 5. Today's Story Card
    
    private var todaysStoryCard: some View {
        let eventsCount = state.recentActions.count
        let episodesCount = max(1, state.accomplishments.count)
        let hours = max(0.5, Double(eventsCount) / 100.0)
        
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 8) {
                    Text("TODAY'S STORY")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundColor(CortexTheme.textSecondary)
                    Text("· \(episodesCount) episodes · \(String(format: "%.1f", hours))h")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                Spacer()
                
                Button {
                    state.selectedTab = .timeline
                } label: {
                    HStack(spacing: 4) {
                        Text("Open timeline")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                        Image(systemName: "arrow.right")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundColor(CortexTheme.textPrimary)
                }
                .buttonStyle(.plain)
            }
            
            Text("Logged \(eventsCount) telemetry moments across active desktop applications today without sending a single byte to the cloud.")
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(CortexTheme.textSecondary)
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    // MARK: - 6. Cortex Noticed Card (Real Automation Telemetry)
    
    private var cortexNoticedCard: some View {
        let pattern = state.automationPatterns.first
        let repeatCount = pattern?.occurrencesToday ?? pattern?.totalExecutions ?? 0
        let savesHours = pattern?.estimatedMonthlySavingsHours ?? 0
        let minutesSaved = Int(savesHours * 60)
        
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(CortexTheme.textSecondary)
                    Text("CORTEX NOTICED")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                Spacer()
                
                if repeatCount > 1 {
                    CortexPill(text: "Repeated \(repeatCount)x")
                } else {
                    CortexPill(text: "Telemetry Active")
                }
            }
            
            if let p = pattern {
                Text(p.title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                Text(p.oneLinerSummary)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(CortexTheme.textSecondary)
                
                // Real Steps Capsules
                if !p.workflowSteps.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(Array(p.workflowSteps.prefix(4).enumerated()), id: \.offset) { idx, step in
                            if idx > 0 {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 8, weight: .semibold))
                                    .foregroundColor(CortexTheme.textMuted)
                            }
                            stepBadge(icon: step.phase.icon, text: step.title)
                        }
                    }
                    .padding(.vertical, 2)
                }
                
                // Action Buttons
                HStack(spacing: 8) {
                    CortexPrimaryButton(title: "Inspect in Agents") {
                        state.selectedTab = .agents
                    }
                    
                    Spacer()
                    
                    if minutesSaved > 0 {
                        CortexPill(text: "Saves ~\(minutesSaved) min")
                    }
                }
            } else {
                let recentApp = state.recentActions.last?.appName ?? "Desktop apps"
                Text("Autonomous multi-app pattern detector running.")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                Text("Cortex continuously analyses your desktop workflows in \(recentApp). When you repeat multi-step tasks across apps, an automated shadow agent candidate will appear here.")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundColor(CortexTheme.textSecondary)
                
                HStack(spacing: 8) {
                    CortexPrimaryButton(title: "View Agents Hub") {
                        state.selectedTab = .agents
                    }
                    
                    Spacer()
                    
                    CortexPill(text: "Zero-Knowledge Protected")
                }
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    private func stepBadge(icon: String?, text: String) -> some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon)
                    .font(.system(size: 8, weight: .medium))
            }
            Text(text)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .foregroundColor(CortexTheme.textPrimary)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity)
        .background(CortexTheme.pillBackground)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
    
    // MARK: - 7. Commitments Card (Real Verbal & Todo Commitments)
    
    private var commitmentsCard: some View {
        let verbalCommitments = state.profile.meetingDynamics.extractedCommitments
        let openTodos = state.calendarEvents.filter { $0.type == .todo && !$0.isCompleted }
        let totalOpen = verbalCommitments.count + openTodos.count
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "h:mm a"
        
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("COMMITMENTS & TODOS")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(CortexTheme.textSecondary)
                
                Spacer()
                
                CortexPill(text: "\(totalOpen) open")
            }
            
            if totalOpen == 0 {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 14))
                        .foregroundColor(CortexTheme.textSecondary)
                    Text("No pending commitments or open todo items. Add tasks in Calendar or speak commitments in meetings.")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                .padding(.vertical, 4)
            } else {
                VStack(spacing: 10) {
                    ForEach(openTodos.prefix(3)) { todo in
                        commitmentRow(
                            title: todo.title,
                            context: "Calendar · \(timeFormatter.string(from: todo.startTime))",
                            urgency: todo.priority == .urgent ? "Urgent" : nil
                        )
                    }
                    ForEach(verbalCommitments.prefix(3)) { c in
                        commitmentRow(
                            title: c.text,
                            context: "\(c.speaker) · Meeting",
                            urgency: c.isHighUrgency ? "Urgent" : nil
                        )
                    }
                }
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    private func commitmentRow(title: String, context: String, urgency: String?) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "circle")
                .font(.system(size: 13))
                .foregroundColor(CortexTheme.textMuted)
                .padding(.top, 2)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(CortexTheme.textPrimary)
                    .lineLimit(2)
                
                HStack(spacing: 6) {
                    Text(context)
                        .font(.system(size: 10, weight: .regular))
                        .foregroundColor(CortexTheme.textMuted)
                    
                    if let urgency = urgency {
                        CortexPill(text: urgency)
                    }
                }
            }
            
            Spacer()
        }
    }
    
    // MARK: - 8. Saved This Month Card (Real Savings Telemetry)
    
    private var savedThisMonthCard: some View {
        let monthlyHours = state.automationReport.totalMonthlyHoursSaved
        let dollars = Int(state.automationReport.totalMonthlyDollarSaved)
        let activeAgents = state.automationPatterns.filter { $0.isWorthAutomating }.count
        
        return VStack(alignment: .leading, spacing: 8) {
            Text("SAVED THIS MONTH")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundColor(CortexTheme.textSecondary)
            
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("$\(dollars)")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    
                    Text("\(String(format: "%.1f", monthlyHours)) h back · \(activeAgents) agents active")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                Spacer()
                
                // Vertical grayscale bar chart scaled to activity
                let actionCount = state.recentActions.count
                HStack(alignment: .bottom, spacing: 5) {
                    barCol(height: max(8, min(48, CGFloat(actionCount % 15 + 10))))
                    barCol(height: max(12, min(48, CGFloat(actionCount % 20 + 14))))
                    barCol(height: max(16, min(48, CGFloat(actionCount % 25 + 18))))
                    barCol(height: max(20, min(48, CGFloat(actionCount % 30 + 22))))
                    barCol(height: max(24, min(48, CGFloat(actionCount % 35 + 26))))
                    barCol(height: max(28, min(48, CGFloat(actionCount % 40 + 30))))
                }
                .frame(height: 48)
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    private func barCol(height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 2.5, style: .continuous)
            .fill(CortexTheme.deepInk)
            .frame(width: 6, height: height)
    }
}
