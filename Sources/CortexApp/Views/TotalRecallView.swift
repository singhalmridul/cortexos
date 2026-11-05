import SwiftUI
import AppKit
import CortexCore
import Layer2_DataEngine

public struct TotalRecallView: View {
    @ObservedObject var state: CortexAppState
    @State private var selectedFilter: String = "All"
    @State private var selectedTimeRange: String = "Today"
    @State private var selectedMomentIndex: Int = 0
    @State private var timeScrubberValue: Double = 1.0
    @State private var queryText: String = ""
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    // MARK: - Real Moment Model mapped from ObservedAction
    
    private struct RealRecallMoment: Identifiable {
        let id: UUID
        let icon: String
        let title: String
        let subtitle: String
        let time: String
        let type: String
        let app: String
        let source: String
        let during: String
        let privacy: String
        let fullContent: String
        let action: ObservedAction
    }
    
    private var allMoments: [RealRecallMoment] {
        let actions: [ObservedAction]
        let cleanQuery = queryText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let isSearching = !cleanQuery.isEmpty
        
        if isSearching {
            let synthesized = RecallAnswerSynthesizer.synthesize(
                query: cleanQuery,
                rawResults: state.searchResults.map { $0.action },
                allRecentActions: state.recentActions,
                calendarEvents: state.calendarEvents,
                profile: state.profile
            )
            
            if !synthesized.matchedActions.isEmpty {
                actions = synthesized.matchedActions
            } else if !state.searchResults.isEmpty {
                // Filter out self-referential echoes where user copied or typed the search query itself
                let filtered = state.searchResults.compactMap { res -> ObservedAction? in
                    let a = res.action
                    if let pay = a.payload?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
                        if pay == cleanQuery || pay.hasPrefix(cleanQuery) {
                            if a.eventType == .clipboardCopy || a.eventType == .textInput {
                                return nil
                            }
                        }
                    }
                    return a
                }
                actions = filtered.isEmpty ? state.searchResults.map { $0.action } : filtered
            } else {
                actions = state.recentActions.reversed()
            }
        } else {
            actions = state.recentActions.reversed()
        }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        
        return actions.map { action in
            let icon: String
            let typeName: String
            let sourceDesc: String
            
            switch action.eventType {
            case .audioTranscribed:
                icon = "waveform"
                typeName = "Speech"
                sourceDesc = "Whisper on-device speech-to-text"
            case .clipboardCopy:
                icon = "doc.on.doc"
                typeName = "Clipboard"
                sourceDesc = "NSPasteboard clipboard capture"
            case .onScreenText:
                icon = "display"
                typeName = "Screen"
                sourceDesc = "Apple Vision Screen OCR"
            case .textInput:
                icon = "keyboard"
                typeName = "Typed"
                sourceDesc = "Accessibility keyboard stream"
            case .fileDownloaded:
                icon = "arrow.down.circle"
                typeName = "Downloads"
                sourceDesc = "Downloads directory monitor"
            default:
                icon = "macwindow"
                typeName = "App"
                sourceDesc = "Active desktop application focus"
            }
            
            let payloadText = action.payload?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let displayTitle: String
            if !payloadText.isEmpty {
                let singleLine = payloadText.replacingOccurrences(of: "\n", with: " ")
                displayTitle = singleLine.count > 80 ? String(singleLine.prefix(80)) + "..." : singleLine
            } else if !action.windowTitle.isEmpty {
                displayTitle = action.windowTitle
            } else {
                displayTitle = action.appName
            }
            
            let displaySubtitle: String
            if !action.windowTitle.isEmpty && action.windowTitle != action.appName {
                displaySubtitle = "\(action.appName) · \(action.windowTitle)"
            } else {
                displaySubtitle = action.appName
            }
            
            let privacyDesc = action.isRedacted 
                ? "PII / secret key scrubbed before indexing" 
                : "Zero-knowledge shield passed · On-device only"
            
            return RealRecallMoment(
                id: action.id,
                icon: icon,
                title: displayTitle,
                subtitle: displaySubtitle,
                time: formatter.string(from: action.timestamp),
                type: typeName,
                app: action.appName,
                source: sourceDesc,
                during: action.windowTitle.isEmpty ? "Desktop session" : action.windowTitle,
                privacy: privacyDesc,
                fullContent: payloadText.isEmpty ? (action.windowTitle.isEmpty ? action.appName : action.windowTitle) : payloadText,
                action: action
            )
        }
    }
    
    private var filteredMoments: [RealRecallMoment] {
        if selectedFilter == "All" {
            return allMoments
        }
        return allMoments.filter { $0.type.lowercased() == selectedFilter.lowercased() }
    }
    
    public var body: some View {
        GeometryReader { geo in
            let availableWidth = max(900, geo.size.width)
            let rightPaneWidth = max(380, min(500, availableWidth * 0.44))
            
            VStack(spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        // ── 1. Top Panel ──
                        topBar
                        
                        // ── 2. Search Input ──
                        searchInputBar
                        
                        // ── 3. Filter Chips ──
                        filterChipsRow
                        
                        // ── 4. AI Answer Card ──
                        aiAnswerCard
                        
                        // ── 5. Main 2-Column Split: Moments List + Inspector ──
                        if filteredMoments.isEmpty {
                            emptyMomentsState
                        } else {
                            HStack(alignment: .top, spacing: 16) {
                                // Left Column: Real Moments List
                                momentsListColumn
                                    .frame(maxWidth: .infinity)
                                
                                // Right Column: Selected Moment Inspector Card
                                inspectorCard
                                    .frame(width: rightPaneWidth)
                            }
                        }
                    }
                    .padding(.horizontal, 28)
                    .padding(.vertical, 18)
                }
                
                // ── 6. Bottom Time Machine Scrubber ──
                timeMachineBar
            }
        }
        .background(CortexTheme.canvasBackground)
        .onAppear {
            queryText = state.searchQuery
            if !queryText.isEmpty {
                state.executeSearch()
            }
        }
        .onChange(of: queryText) { newQuery in
            if state.searchQuery != newQuery {
                state.searchQuery = newQuery
                state.executeSearch()
                selectedMomentIndex = 0
            }
        }
        .onChange(of: state.searchQuery) { newQuery in
            if queryText != newQuery {
                queryText = newQuery
                state.executeSearch()
                selectedMomentIndex = 0
            }
        }
    }
    
    // MARK: - 1. Top Bar
    
    private var topBar: some View {
        let totalCount = max(state.recentActions.count, allMoments.count)
        let fullName = NSFullUserName()
        let initial = String(fullName.prefix(1)).uppercased()
        
        return HStack(spacing: 12) {
            HStack(spacing: 10) {
                Text("Recall")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                HStack(spacing: 5) {
                    Image(systemName: "cube.fill")
                        .font(.system(size: 9))
                        .foregroundColor(CortexTheme.textSecondary)
                    Text("\(totalCount) moments indexed today")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(CortexTheme.pillBackground)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(CortexTheme.pillBorder, lineWidth: 0.8))
                
                HStack(spacing: 5) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 9))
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
            
            Spacer()
            
            // Time range selector: Today | This week | All time
            HStack(spacing: 2) {
                ForEach(["Today", "This week", "All time"], id: \.self) { range in
                    let isSelected = selectedTimeRange == range
                    Button {
                        selectedTimeRange = range
                    } label: {
                        Text(range)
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
            
            // Bell Button
            Circle()
                .fill(Color.white)
                .frame(width: 28, height: 28)
                .overlay(Circle().stroke(CortexTheme.cardBorder, lineWidth: 1))
                .overlay(
                    Image(systemName: "bell")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(CortexTheme.textSecondary)
                )
            
            // Real User Avatar
            Circle()
                .fill(CortexTheme.deepInk)
                .frame(width: 28, height: 28)
                .overlay(
                    Text(initial.isEmpty ? "A" : initial)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                )
        }
    }
    
    // MARK: - 2. Search Input Bar
    
    private var searchInputBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(CortexTheme.textSecondary)
            
            TextField("Search speech, screen OCR, clipboard, or keystrokes...", text: $queryText)
                .textFieldStyle(.plain)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
                .onSubmit {
                    state.searchQuery = queryText
                    state.executeSearch()
                    selectedMomentIndex = 0
                }
            
            if !queryText.isEmpty {
                Button {
                    queryText = ""
                    state.searchQuery = ""
                    state.executeSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(CortexTheme.textMuted)
                }
                .buttonStyle(.plain)
            }
            
            Spacer()
            
            // Natural language pill
            HStack(spacing: 5) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10))
                    .foregroundColor(CortexTheme.textSecondary)
                Text("FTS5 indexed")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(CortexTheme.pillBackground)
            .clipShape(Capsule())
            
            Text("return")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(CortexTheme.textMuted)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 0.8))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.015), radius: 4, y: 1)
    }
    
    // MARK: - 3. Filter Chips Row
    
    private var filterChipsRow: some View {
        let screenCount = allMoments.filter { $0.type == "Screen" }.count
        let speechCount = allMoments.filter { $0.type == "Speech" }.count
        let clipCount = allMoments.filter { $0.type == "Clipboard" }.count
        let typedCount = allMoments.filter { $0.type == "Typed" }.count
        let totalCount = allMoments.count
        
        return HStack(spacing: 8) {
            filterChip(title: "All", count: totalCount, icon: nil)
            filterChip(title: "Screen", count: screenCount, icon: "display")
            filterChip(title: "Speech", count: speechCount, icon: "waveform")
            filterChip(title: "Clipboard", count: clipCount, icon: "doc.on.doc")
            filterChip(title: "Typed", count: typedCount, icon: "keyboard")
            
            Spacer()
            
            HStack(spacing: 5) {
                Image(systemName: "clock")
                    .font(.system(size: 10))
                    .foregroundColor(CortexTheme.textMuted)
                Text("Today · Real-time Feed")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(CortexTheme.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.white)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(CortexTheme.cardBorder, lineWidth: 0.8))
        }
    }
    
    private func filterChip(title: String, count: Int, icon: String?) -> some View {
        let isSelected = selectedFilter.lowercased() == title.lowercased()
        
        return Button {
            selectedFilter = title
            selectedMomentIndex = 0
        } label: {
            HStack(spacing: 5) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 9, weight: .medium))
                }
                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                Text("\(count)")
                    .font(.system(size: 10, weight: .regular, design: .rounded))
                    .opacity(0.8)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(isSelected ? CortexTheme.deepInk : Color.white)
            .foregroundColor(isSelected ? .white : CortexTheme.textPrimary)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isSelected ? Color.clear : CortexTheme.cardBorder, lineWidth: 0.8)
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - 4. AI Answer Card (WF 02 Design & Synthesis)
    
    private var aiAnswerCard: some View {
        let cleanQuery = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        let isSearchActive = !cleanQuery.isEmpty
        
        let answer = RecallAnswerSynthesizer.synthesize(
            query: cleanQuery,
            rawResults: filteredMoments.map { $0.action },
            allRecentActions: state.recentActions,
            calendarEvents: state.calendarEvents,
            profile: state.profile
        )
        
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(CortexTheme.deepInk)
                    .frame(width: 22, height: 22)
                    .overlay(
                        Image(systemName: isSearchActive ? "sparkles" : "brain.head.profile")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white)
                    )
                
                Text(isSearchActive ? "ANSWER" : "LOCAL MEMORY VAULT")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(CortexTheme.textPrimary)
                
                if isSearchActive {
                    Text("· \(answer.momentCount) moment\(answer.momentCount == 1 ? "" : "s") · \(String(format: "%.2f", answer.latencySeconds))s · on-device")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(CortexTheme.textMuted)
                } else {
                    Text("· \(allMoments.count) moments available")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(CortexTheme.textMuted)
                }
                
                Spacer()
            }
            
            if isSearchActive {
                // Natural Language Serif Answer (WF 02 / WF 08)
                Text(LocalizedStringKey(answer.summaryText))
                    .font(.system(size: 16.5, weight: .regular, design: .serif))
                    .foregroundColor(CortexTheme.textPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                
                HStack(spacing: 10) {
                    if let snippet = answer.keySnippet, !snippet.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: answer.keyLink != nil ? "link" : (snippet.contains("\"") ? "quote.bubble" : "doc.text"))
                                .font(.system(size: 10))
                                .foregroundColor(CortexTheme.textSecondary)
                            Text(snippet)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(CortexTheme.textPrimary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(CortexTheme.pillBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(CortexTheme.pillBorder, lineWidth: 0.8))
                    }
                    
                    CortexPrimaryButton(title: answer.keyLink != nil ? "Copy link" : "Copy snippet") {
                        NSPasteboard.general.clearContents()
                        let toCopy = answer.keyLink ?? answer.keySnippet ?? answer.summaryText
                        NSPasteboard.general.setString(toCopy, forType: .string)
                    }
                    
                    let targetApp = answer.sourceApp.components(separatedBy: " ").first ?? "Finder"
                    CortexSecondaryButton(title: "Open \(targetApp)") {
                        if let link = answer.keyLink, let url = URL(string: link), link.hasPrefix("http") {
                            NSWorkspace.shared.open(url)
                        } else {
                            NSWorkspace.shared.launchApplication(targetApp)
                        }
                    }
                    
                    Spacer()
                    
                    if let top = filteredMoments.first {
                        sourceBadge(icon: top.icon, text: "\(top.type) · \(top.time)")
                    }
                }
            } else {
                let activeApps = Array(Set(allMoments.map { $0.app })).prefix(4).joined(separator: " · ")
                Text(allMoments.isEmpty 
                    ? "Observing your desktop in real-time. As you use applications, browse, or speak, moments will be indexed here with zero-knowledge privacy."
                    : "Indexed moments across \(activeApps.isEmpty ? "your workspace" : activeApps). Type any keyword above or click on an item below to inspect the full transcript.")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundColor(CortexTheme.textSecondary)
                    .lineSpacing(3)
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    private func sourceBadge(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9))
                .foregroundColor(CortexTheme.textSecondary)
            Text(text)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(CortexTheme.textSecondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(CortexTheme.pillBackground)
        .clipShape(Capsule())
    }
    
    // MARK: - 5. Empty State View
    
    private var emptyMomentsState: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 28))
                .foregroundColor(CortexTheme.textMuted)
                .padding(.top, 24)
            
            Text("No moments found for '\(selectedFilter)'")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
            
            Text("Try searching for another keyword or switch to 'All' to browse recent screen OCR, speech, and clipboard events.")
                .font(.system(size: 12))
                .foregroundColor(CortexTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
                .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity)
        .cortexCard(cornerRadius: 12, padding: 24)
    }
    
    // MARK: - 6. Moments List Column (Real Items)
    
    private var momentsListColumn: some View {
        VStack(spacing: 10) {
            ForEach(Array(filteredMoments.prefix(40).enumerated()), id: \.element.id) { index, moment in
                let isSelected = selectedMomentIndex == index
                Button {
                    selectedMomentIndex = index
                } label: {
                    HStack(alignment: .top, spacing: 12) {
                        Circle()
                            .fill(CortexTheme.pillBackground)
                            .frame(width: 28, height: 28)
                            .overlay(
                                Image(systemName: moment.icon)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(CortexTheme.textPrimary)
                            )
                        
                        VStack(alignment: .leading, spacing: 3) {
                            Text(moment.title)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundColor(CortexTheme.textPrimary)
                                .lineLimit(1)
                            
                            Text(moment.subtitle)
                                .font(.system(size: 10, weight: .regular))
                                .foregroundColor(CortexTheme.textSecondary)
                                .lineLimit(1)
                        }
                        
                        Spacer()
                        
                        Text(moment.time)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(CortexTheme.textMuted)
                    }
                    .padding(12)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isSelected ? CortexTheme.deepInk : CortexTheme.cardBorder, lineWidth: isSelected ? 1.5 : 1)
                    )
                    .shadow(color: Color.black.opacity(isSelected ? 0.03 : 0.01), radius: 3, y: 1)
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    // MARK: - 7. Inspector Card (Real Selected Moment)
    
    private var inspectorCard: some View {
        let safeIndex = min(max(0, selectedMomentIndex), max(0, filteredMoments.count - 1))
        guard !filteredMoments.isEmpty else {
            return AnyView(EmptyView())
        }
        let moment = filteredMoments[safeIndex]
        
        return AnyView(
            VStack(alignment: .leading, spacing: 14) {
                // Header
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: moment.icon)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(CortexTheme.textSecondary)
                        Text("\(moment.type) → \(moment.app)")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(CortexTheme.textPrimary)
                            .lineLimit(1)
                        Text(moment.time)
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundColor(CortexTheme.textMuted)
                    }
                    
                    Spacer()
                }
                
                // Real Content / Transcript Preview Box
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        Text(moment.app)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(CortexTheme.textPrimary)
                        Text("Captured Payload")
                            .font(.system(size: 9, weight: .medium))
                            .foregroundColor(CortexTheme.textMuted)
                    }
                    .padding(.bottom, 2)
                    
                    ScrollView(.vertical, showsIndicators: true) {
                        Text(moment.fullContent)
                            .font(.system(size: 11, weight: .regular, design: .monospaced))
                            .foregroundColor(CortexTheme.textPrimary)
                            .lineSpacing(3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(maxHeight: 160)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CortexTheme.pillBackground.opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CortexTheme.cardBorderSubtle, lineWidth: 1))
                
                // Metadata Grid
                VStack(spacing: 8) {
                    metaRow(label: "App", value: moment.app)
                    metaRow(label: "Source", value: moment.source)
                    metaRow(label: "Context", value: moment.during)
                    metaRow(label: "Privacy", value: moment.privacy)
                }
                .padding(.vertical, 4)
                
                // Action Buttons
                HStack(spacing: 8) {
                    CortexPrimaryButton(title: "Switch to \(moment.app.components(separatedBy: " ").first ?? "App")", rightArrow: true) {
                        NSWorkspace.shared.launchApplication(moment.app.components(separatedBy: " ").first ?? "Finder")
                    }
                    
                    CortexSecondaryButton(title: "Copy text") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(moment.fullContent, forType: .string)
                    }
                }
            }
            .cortexCard(cornerRadius: 12, padding: 18)
        )
    }
    
    private func metaRow(label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(CortexTheme.textMuted)
                .frame(width: 60, alignment: .leading)
            
            Text(value)
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(CortexTheme.textPrimary)
                .lineLimit(2)
            
            Spacer()
        }
    }
    
    // MARK: - 8. Bottom Time Machine Scrubber
    
    private var timeMachineBar: some View {
        let matchCount = filteredMoments.count
        
        return HStack(spacing: 16) {
            HStack(spacing: 6) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(CortexTheme.textSecondary)
                
                Text("TIME MACHINE")
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .tracking(1.0)
                    .foregroundColor(CortexTheme.textSecondary)
                
                Text("TODAY")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(CortexTheme.textMuted)
            }
            
            // Slider / Track
            GeometryReader { sliderGeo in
                ZStack(alignment: .leading) {
                    // Track Background
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(CortexTheme.pillBackground)
                        .frame(height: 6)
                    
                    // Match Distribution Markers
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(CortexTheme.deepInk)
                        .frame(width: sliderGeo.size.width * CGFloat(timeScrubberValue), height: 6)
                }
                .frame(maxHeight: .infinity, alignment: .center)
            }
            .frame(height: 16)
            
            // Match count pill
            Text("\(matchCount) moments")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(CortexTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Color.white)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(CortexTheme.cardBorder, lineWidth: 0.8))
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 10)
        .background(Color.white)
        .overlay(
            Rectangle()
                .fill(CortexTheme.cardBorder)
                .frame(height: 1),
            alignment: .top
        )
    }
}
