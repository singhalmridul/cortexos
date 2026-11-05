import SwiftUI
import AppKit
import CortexCore
import Layer2_DataEngine
import Layer3_UnderstandingEngine

public struct CommandHUDView: View {
    @ObservedObject var state: CortexAppState
    @Binding var isPresented: Bool
    
    @State private var queryText: String = ""
    @SwiftUI.FocusState private var isInputFocused: Bool
    
    private var synthesizedAnswer: SynthesizedRecallAnswer? {
        let trimmed = queryText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        
        let results = DataEngine.shared.queryAPI.search(query: trimmed, limit: 50).map { $0.action }
        return RecallAnswerSynthesizer.synthesize(
            query: trimmed,
            rawResults: results,
            allRecentActions: state.recentActions,
            calendarEvents: state.calendarEvents,
            profile: state.profile
        )
    }
    
    public init(state: CortexAppState, isPresented: Binding<Bool>) {
        self.state = state
        self._isPresented = isPresented
    }
    
    private let hudWidth: CGFloat = 680
    
    public var body: some View {
        ZStack {
            // Semi-transparent backdrop blur
            Color.black.opacity(0.28)
                .edgesIgnoringSafeArea(.all)
                .onTapGesture {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        isPresented = false
                    }
                }
            
            VStack(spacing: 16) {
                // ── Main Floating HUD Card (WF 08) ──
                VStack(alignment: .leading, spacing: 0) {
                    // 1. Top Search Header
                    searchHeaderRow
                        .padding(.horizontal, 22)
                        .padding(.top, 18)
                        .padding(.bottom, 16)
                    
                    Divider().opacity(0.7)
                    
                    // 2. Body: Synthesized Answer (if active) + "Try Asking" Suggestions (matching WF 08)
                    if let answer = synthesizedAnswer, !queryText.trimmingCharacters(in: .whitespaces).isEmpty {
                        answerSection(answer)
                            .padding(.horizontal, 22)
                            .padding(.top, 18)
                            .padding(.bottom, 14)
                        
                        Divider().opacity(0.7)
                    }
                    
                    tryAskingSection
                        .padding(.horizontal, 22)
                        .padding(.vertical, 14)
                    
                    Divider().opacity(0.7)
                    
                    // 3. Bottom Status Footer
                    hudFooterRow
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color(red: 0.985, green: 0.988, blue: 0.992))
                }
                .frame(width: hudWidth)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(CortexTheme.cardBorder, lineWidth: 1.2)
                )
                .shadow(color: Color.black.opacity(0.18), radius: 32, y: 16)
                .shadow(color: Color.black.opacity(0.06), radius: 8, y: 4)
                
                // ── Floating Summon Pill ──
                HStack(spacing: 6) {
                    Text("Summon from anywhere")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(CortexTheme.textSecondary)
                    
                    Text("⌘ Shift Space")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(CortexTheme.textPrimary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 0.8))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.95))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(CortexTheme.cardBorder, lineWidth: 1))
                .shadow(color: Color.black.opacity(0.08), radius: 8, y: 3)
            }
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                isInputFocused = true
            }
            if !state.commandHUDQuery.isEmpty {
                queryText = state.commandHUDQuery
            }
        }
    }
    
    // MARK: - 1. Search Header Row
    
    private var searchHeaderRow: some View {
        HStack(spacing: 12) {
            CortexLogoView(size: 26, color: CortexTheme.textPrimary)
            
            TextField("where did I put the tracking link from 3 PM?", text: $queryText)
                .textFieldStyle(.plain)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .focused($isInputFocused)
            
            Spacer()
            
            // ESC key badge
            Button {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                    isPresented = false
                }
            } label: {
                Text("esc")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundColor(CortexTheme.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.escape, modifiers: [])
        }
    }
    
    // MARK: - 2. Answer Section (Matching WF 08)
    
    private func answerSection(_ answer: SynthesizedRecallAnswer) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header: ANSWER · 3 moments · 0.04 s · on-device
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(CortexTheme.textSecondary)
                
                Text("ANSWER")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(CortexTheme.textSecondary)
                
                Text("· \(answer.momentCount) moments · \(String(format: "%.2f", answer.latencySeconds))s · on-device")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(CortexTheme.textMuted)
                
                Spacer()
            }
            
            // Natural Language Synthesized Body
            Text(LocalizedStringKey(answer.summaryText))
                .font(.system(size: 17, weight: .regular, design: .serif))
                .foregroundColor(CortexTheme.textPrimary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            
            // Key Snippet Pill + Action Buttons
            if let snippet = answer.keySnippet, !snippet.isEmpty {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: snippet.contains("http") ? "link" : "doc.text")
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
                    
                    CortexPrimaryButton(title: "Copy") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(snippet, forType: .string)
                    }
                    
                    let appTarget = answer.sourceApp.components(separatedBy: " ").first ?? "Finder"
                    CortexSecondaryButton(title: "Open in \(appTarget) →") {
                        if let link = answer.keyLink, let url = URL(string: link), link.hasPrefix("http") {
                            NSWorkspace.shared.open(url)
                        } else {
                            NSWorkspace.shared.launchApplication(appTarget)
                        }
                        isPresented = false
                    }
                    
                    Spacer()
                }
                .padding(.top, 4)
            }
        }
    }
    
    // MARK: - 3. Try Asking Section (Matching WF 08)
    
    private var tryAskingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TRY ASKING")
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .tracking(1.0)
                .foregroundColor(CortexTheme.textMuted)
                .padding(.bottom, 2)
            
            VStack(spacing: 6) {
                suggestionRow(
                    icon: "clock.arrow.circlepath",
                    title: "Resume today's workspace",
                    subtitle: "Editor tabs, active files, and terminal windows left open",
                    shortcut: "⌘ 1",
                    keyDigit: "1",
                    query: "Where did I leave off today?"
                )
                
                suggestionRow(
                    icon: "waveform",
                    title: "What did I promise in meetings this week?",
                    subtitle: "\(state.profile.meetingDynamics.extractedCommitments.count) commitments detected across active meetings",
                    shortcut: "⌘ 2",
                    keyDigit: "2",
                    query: "What commitments and action items did I agree to in meetings?"
                )
                
                let patternCount = state.automationPatterns.count
                let topPattern = state.automationPatterns.first?.title ?? "multi-app workflow"
                suggestionRow(
                    icon: "sparkles",
                    title: "Turn repeated tasks into an agent",
                    subtitle: "\(patternCount) pattern candidates detected · \(topPattern)",
                    shortcut: "⌘ 3",
                    keyDigit: "3",
                    query: "Show me repeated tasks ready to automate"
                )
                
                suggestionRow(
                    icon: "doc.text.magnifyingglass",
                    title: "Who did I meet with in Google Meet?",
                    subtitle: "Recent meeting attendance, calls, and spoken participants",
                    shortcut: "⌘ 4",
                    keyDigit: "4",
                    query: "with whom did i meet in google meet ?"
                )
            }
        }
    }
    
    private func suggestionRow(icon: String, title: String, subtitle: String, shortcut: String, keyDigit: KeyEquivalent, query: String) -> some View {
        Button {
            queryText = query
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(CortexTheme.pillBackground)
                    .frame(width: 28, height: 28)
                    .overlay(
                        Image(systemName: icon)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(CortexTheme.textPrimary)
                    )
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    
                    Text(subtitle)
                        .font(.system(size: 10.5, weight: .regular))
                        .foregroundColor(CortexTheme.textSecondary)
                        .lineLimit(1)
                }
                
                Spacer()
                
                Text(shortcut)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(CortexTheme.textMuted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 0.8))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(keyDigit, modifiers: .command)
    }
    
    // MARK: - 4. Bottom Footer Row
    
    private var hudFooterRow: some View {
        let totalMoments = max(state.recentActions.count, 1)
        
        return HStack {
            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 10))
                    .foregroundColor(CortexTheme.textSecondary)
                
                Text("Searching \(totalMoments) moments of memory on this Mac")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(CortexTheme.textSecondary)
            }
            
            Spacer()
            
            HStack(spacing: 10) {
                HStack(spacing: 4) {
                    Text("navigate")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundColor(CortexTheme.textMuted)
                    Text("↑↓")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                HStack(spacing: 4) {
                    Text("open")
                        .font(.system(size: 10, weight: .regular))
                        .foregroundColor(CortexTheme.textMuted)
                    Text("return")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(CortexTheme.textSecondary)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 0.6))
                }
            }
        }
    }
}
