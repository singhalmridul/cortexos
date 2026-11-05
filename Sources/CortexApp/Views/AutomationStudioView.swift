import SwiftUI
import CortexCore

public struct AutomationStudioView: View {
    @ObservedObject var state: CortexAppState
    @State private var selectedMermaidPattern: RepeatedTaskPattern? = nil
    @State private var selectedPlaybookPattern: RepeatedTaskPattern? = nil
    @State private var selectedCategory: String = "All"
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    private var categories: [String] {
        var cats = ["All"]
        let distinct = Set(state.automationPatterns.map { $0.category })
        cats.append(contentsOf: distinct.sorted())
        return cats
    }
    
    private var filteredPatterns: [RepeatedTaskPattern] {
        if selectedCategory == "All" {
            return state.automationPatterns
        }
        return state.automationPatterns.filter { $0.category == selectedCategory }
    }
    
    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // ── Top Header (WF 03 · Agents) ──
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Agents")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                                .foregroundColor(CortexTheme.textPrimary)
                            
                            let readyCount = state.automationPatterns.filter { $0.isWorthAutomating }.count
                            Text("\(state.automationPatterns.count) Candidates · \(readyCount) Ready to graduate · 1 Active shadow agent")
                                .font(.system(size: 12, weight: .regular))
                                .foregroundColor(CortexTheme.textSecondary)
                        }
                        
                        Spacer()
                        
                        // Hourly Rate Adjustment
                        HStack(spacing: 8) {
                            Image(systemName: "dollarsign.circle.fill")
                                .font(.system(size: 13))
                                .foregroundColor(CortexTheme.emeraldGreen)
                            Text("Rate:")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(CortexTheme.textSecondary)
                            Slider(value: $state.userHourlyRate, in: 25...250, step: 5)
                                .frame(width: 80)
                            Text("$\(Int(state.userHourlyRate))/hr")
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundColor(CortexTheme.textPrimary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(CortexTheme.cardBorder, lineWidth: 1)
                        )
                    }
                }
                
                // ── Overall Automation Readiness Score Card ──
                overallReadinessCard
                
                // ── Category Filter Tabs ──
                if categories.count > 1 {
                    HStack(spacing: 6) {
                        ForEach(categories, id: \.self) { cat in
                            let isSelected = selectedCategory == cat
                            Button {
                                selectedCategory = cat
                            } label: {
                                Text(cat)
                                    .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(isSelected ? CortexTheme.deepInk : Color.white)
                                    .foregroundColor(isSelected ? .white : CortexTheme.textSecondary)
                                    .clipShape(Capsule())
                                    .overlay(
                                        Capsule().stroke(isSelected ? Color.clear : CortexTheme.cardBorder, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                    }
                }
                
                // ── Candidate Real Workflow Cards ──
                if filteredPatterns.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 16) {
                        ForEach(filteredPatterns) { pattern in
                            workflowCard(pattern)
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .background(CortexTheme.canvasBackground)
        .sheet(item: $selectedMermaidPattern) { pattern in
            MermaidWorkflowSheetView(pattern: pattern)
        }
        .sheet(item: $selectedPlaybookPattern) { pattern in
            PlaybookSheetView(pattern: pattern)
        }
        .onAppear {
            if CommandLine.arguments.contains("--open-script") && selectedPlaybookPattern == nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    if let first = state.automationPatterns.first {
                        selectedPlaybookPattern = first
                    }
                }
            } else if CommandLine.arguments.contains("--open-diagram") && selectedMermaidPattern == nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    if let first = state.automationPatterns.first {
                        selectedMermaidPattern = first
                    }
                }
            }
        }
        .onChange(of: state.automationPatterns.count) { count in
            if count > 0 {
                if CommandLine.arguments.contains("--open-script") && selectedPlaybookPattern == nil {
                    selectedPlaybookPattern = state.automationPatterns.first
                } else if CommandLine.arguments.contains("--open-diagram") && selectedMermaidPattern == nil {
                    selectedMermaidPattern = state.automationPatterns.first
                }
            }
        }
    }
    
    // MARK: - Overall Readiness Score Hero
    
    private var overallReadinessCard: some View {
        let report = state.automationReport
        return HStack(alignment: .top, spacing: 20) {
            // Score Gauge Ring / Pill
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .stroke(Color(red: 0.92, green: 0.93, blue: 0.95), lineWidth: 8)
                        .frame(width: 72, height: 72)
                    
                    Circle()
                        .trim(from: 0.0, to: CGFloat(Double(report.overallScore) / 100.0))
                        .stroke(
                            report.overallScore >= 85 ? CortexTheme.emeraldGreen : CortexTheme.signalBlue,
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 72, height: 72)
                    
                    VStack(spacing: 0) {
                        Text("\(report.overallScore)")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(CortexTheme.textPrimary)
                        Text("/100")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(CortexTheme.textMuted)
                    }
                }
                
                Text(report.readinessTier)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(CortexTheme.emeraldGreen.opacity(0.12))
                    .foregroundColor(CortexTheme.emeraldGreen)
                    .clipShape(Capsule())
            }
            
            // Details
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Overall Automation Readiness")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    Spacer()
                    Label(report.observationDaysLogged == 1 ? "Observed Today" : "Observed across \(report.observationDaysLogged) Days", systemImage: "calendar.badge.clock")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(CortexTheme.textMuted)
                }
                
                Text(report.summaryText)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(CortexTheme.textSecondary)
                    .lineLimit(2)
                
                Divider().opacity(0.5).padding(.vertical, 2)
                
                // Key aggregate metrics
                HStack(spacing: 24) {
                    metricItem(
                        label: "Monthly Hours Saved",
                        value: String(format: "%.1f hrs", report.totalMonthlyHoursSaved),
                        color: CortexTheme.emeraldGreen
                    )
                    metricItem(
                        label: "Projected Value",
                        value: "$\(Int(report.totalMonthlyDollarSaved)) / mo",
                        color: CortexTheme.synapseViolet
                    )
                    metricItem(
                        label: "Qualified Candidates",
                        value: "\(report.verifiedCandidateCount) Tasks",
                        color: CortexTheme.signalBlue
                    )
                }
            }
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
    
    private func metricItem(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .tracking(0.6)
                .foregroundColor(CortexTheme.textMuted)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(color)
        }
    }
    
    // MARK: - Individual Workflow Card
    
    private func workflowCard(_ pattern: RepeatedTaskPattern) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top Bar
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(pattern.title)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(CortexTheme.textPrimary)
                        
                        CortexPill(text: pattern.category, tint: CortexTheme.signalBlue, bgOpacity: 0.1)
                    }
                    
                    Text(pattern.oneLinerSummary)
                        .font(.system(size: 11))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                Spacer()
                
                // Individual Score Badge & Verdict
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("Score: \(pattern.automationScore)/100")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background((pattern.automationScore >= 90 ? CortexTheme.emeraldGreen : CortexTheme.signalBlue).opacity(0.12))
                            .foregroundColor(pattern.automationScore >= 90 ? CortexTheme.emeraldGreen : CortexTheme.signalBlue)
                            .clipShape(Capsule())
                        
                        if pattern.isWorthAutomating {
                            Label("Worth Automating", systemImage: "checkmark.seal.fill")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(CortexTheme.emeraldGreen.opacity(0.12))
                                .foregroundColor(CortexTheme.emeraldGreen)
                                .clipShape(Capsule())
                        }
                    }
                    
                    Text(pattern.observedDays == 1 ? "Observed today (\(pattern.totalExecutions) runs logged)" : "Observed across \(pattern.observedDays) days (\(pattern.totalExecutions) runs)")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundColor(CortexTheme.textMuted)
                }
            }
            
            // Justification Banner
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10))
                    .foregroundColor(CortexTheme.synapseViolet)
                    .padding(.top, 1)
                Text(pattern.worthAutomatingReason)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(CortexTheme.textPrimary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(red: 0.98, green: 0.975, blue: 1.0))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(CortexTheme.synapseViolet.opacity(0.2), lineWidth: 1)
            )
            
            // Workflow Pipeline
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("WORKFLOW PIPELINE (INPUT ➔ PROCESSING ➔ OUTPUT)")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(0.6)
                        .foregroundColor(CortexTheme.textMuted)
                    Spacer()
                    Button {
                        selectedMermaidPattern = pattern
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "point.filled.topleft.down.curvedto.point.bottomright.up")
                            Text("View Mermaid Diagram")
                        }
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.synapseViolet)
                    }
                    .buttonStyle(.plain)
                }
                
                // Pipeline Stages Flow
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(pattern.workflowSteps.enumerated()), id: \.element.id) { index, step in
                            stageNode(step: step)
                            
                            if index < pattern.workflowSteps.count - 1 {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(CortexTheme.textMuted)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            
            Divider().opacity(0.5)
            
            // Footer: Savings & Action Buttons
            HStack {
                HStack(spacing: 14) {
                    Label("~\(Int(pattern.averageDurationSeconds))s/run", systemImage: "timer")
                    Label("\(String(format: "%.1f", pattern.estimatedMonthlySavingsHours))h/month saved", systemImage: "clock.arrow.circlepath")
                        .foregroundColor(CortexTheme.emeraldGreen)
                    Label("$\(Int(pattern.estimatedMonthlyDollarSavings))/mo value", systemImage: "dollarsign.circle")
                        .foregroundColor(CortexTheme.synapseViolet)
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(CortexTheme.textSecondary)
                
                Spacer()
                
                CortexPrimaryButton(title: "Open Automation Script", icon: "terminal.fill") {
                    selectedPlaybookPattern = pattern
                }
            }
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
    
    private func stageNode(step: WorkflowStep) -> some View {
        let (icon, color) = stageMeta(step.phase)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 8))
                Text(step.phase.rawValue.uppercased())
                    .font(.system(size: 8, weight: .heavy, design: .rounded))
                Spacer()
                Text("\(step.typicalDurationSecs)s")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundColor(CortexTheme.textMuted)
            }
            .foregroundColor(color)
            
            Text(step.title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
                .lineLimit(1)
            
            Text(step.detail)
                .font(.system(size: 9.5))
                .foregroundColor(CortexTheme.textSecondary)
                .lineLimit(2)
                .frame(width: 140, alignment: .leading)
        }
        .padding(10)
        .frame(width: 160)
        .background(color.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(color.opacity(0.2), lineWidth: 1)
        )
    }
    
    private func stageMeta(_ phase: WorkflowStep.WorkflowPhase) -> (String, Color) {
        switch phase {
        case .trigger: return ("bolt.fill", CortexTheme.signalBlue)
        case .input: return ("tray.and.arrow.down.fill", CortexTheme.synapseViolet)
        case .processing: return ("gearshape.2.fill", CortexTheme.amberWarning)
        case .waiting: return ("hourglass", CortexTheme.coralRed)
        case .output: return ("checkmark.seal.fill", CortexTheme.emeraldGreen)
        }
    }
    
    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "bolt.badge.clock")
                .font(.system(size: 32))
                .foregroundColor(CortexTheme.textMuted)
            Text("No High-Impact Automations Detected")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
            Text("Second Brain observes your multi-step tasks over several days. Simple tab switching is ignored—only real workflows with inputs, processing, waiting, and outputs are scored.")
                .font(.system(size: 11))
                .foregroundColor(CortexTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
        }
        .padding(36)
        .frame(maxWidth: .infinity)
        .cortexCard(cornerRadius: 14, padding: 24)
    }
}

// MARK: - Mermaid Workflow Sheet

struct MermaidWorkflowSheetView: View {
    let pattern: RepeatedTaskPattern
    @Environment(\.dismiss) var dismiss
    @State private var copied = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(pattern.title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(CortexTheme.textPrimary)
                        Text("Score: \(pattern.automationScore)/100")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(CortexTheme.emeraldGreen.opacity(0.12))
                            .foregroundColor(CortexTheme.emeraldGreen)
                            .clipShape(Capsule())
                    }
                    Text("Visual Workflow Architecture & Execution Pipeline")
                        .font(.system(size: 11))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            
            Divider().opacity(0.5)
            
            // Visual Pipeline Diagram
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("PIPELINE EXECUTION FLOW")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.0)
                        .foregroundColor(CortexTheme.textMuted)
                    
                    // Crystal Clear Flowchart Nodes with Vertical Connectors
                    VStack(spacing: 0) {
                        ForEach(Array(pattern.workflowSteps.enumerated()), id: \.element.id) { idx, step in
                            clearStageRow(index: idx + 1, step: step, isLast: idx == pattern.workflowSteps.count - 1)
                        }
                    }
                    
                    Divider().opacity(0.5).padding(.vertical, 4)
                    
                    // Mermaid Architecture Export Block
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("MERMAID SYNTAX (COMPATIBLE WITH NOTION & GITHUB)")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundColor(CortexTheme.textMuted)
                            Spacer()
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(pattern.mermaidDiagram, forType: .string)
                                copied = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                    Text(copied ? "Copied Mermaid Code!" : "Copy Mermaid Code")
                                }
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundColor(CortexTheme.synapseViolet)
                            }
                            .buttonStyle(.plain)
                        }
                        
                        Text(pattern.mermaidDiagram)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundColor(CortexTheme.slateHeading)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color(red: 0.95, green: 0.96, blue: 0.97))
                            .cornerRadius(6)
                    }
                }
                .padding(.vertical, 4)
            }
            
            // Footer
            HStack {
                Text(pattern.worthAutomatingReason)
                    .font(.system(size: 11))
                    .foregroundColor(CortexTheme.textSecondary)
                Spacer()
                Text("$\(Int(pattern.estimatedMonthlyDollarSavings))/mo value")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.emeraldGreen)
            }
        }
        .padding(20)
        .frame(width: 680, height: 580)
        .background(Color.white)
    }
    
    @ViewBuilder
    private func clearStageRow(index: Int, step: WorkflowStep, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                // Step sequence circle
                Text("\(index)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .frame(width: 24, height: 24)
                    .background(stageColor(step.phase))
                    .clipShape(Circle())
                
                // Phase tag
                Text(step.phase.rawValue.uppercased())
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .foregroundColor(stageColor(step.phase))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(stageColor(step.phase).opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                
                // Title
                Text(step.title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                Spacer()
                
                // Duration Badge
                Text("\(step.typicalDurationSecs)s")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(CortexTheme.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color(red: 0.93, green: 0.94, blue: 0.96))
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(CortexTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.015), radius: 2, y: 1)
            
            // Step detail line
            HStack {
                Text(step.detail)
                    .font(.system(size: 11))
                    .foregroundColor(CortexTheme.textSecondary)
                Spacer()
            }
            .padding(.leading, 48)
            .padding(.top, 4)
            .padding(.bottom, isLast ? 4 : 8)
            
            // Connecting Arrow
            if !isLast {
                HStack {
                    VStack(spacing: 2) {
                        Rectangle()
                            .fill(CortexTheme.cardBorder)
                            .frame(width: 2, height: 10)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(CortexTheme.textMuted)
                    }
                    .frame(width: 24)
                    Spacer()
                }
                .padding(.bottom, 6)
            }
        }
    }
    
    private func stageColor(_ phase: WorkflowStep.WorkflowPhase) -> Color {
        switch phase {
        case .trigger: return CortexTheme.signalBlue
        case .input: return CortexTheme.synapseViolet
        case .processing: return CortexTheme.amberWarning
        case .waiting: return CortexTheme.coralRed
        case .output: return CortexTheme.emeraldGreen
        }
    }
}

// MARK: - Playbook Sheet (Clear Diagram + Executable Script Runner)

struct PlaybookSheetView: View {
    let pattern: RepeatedTaskPattern
    @Environment(\.dismiss) var dismiss
    
    enum PlaybookTab: String, CaseIterable {
        case script = "⚡ Automation Script"
        case diagram = "📊 Workflow Diagram"
        case sop = "📋 Playbook SOP"
    }
    
    @State private var selectedTab: PlaybookTab = .script
    @State private var copied = false
    @State private var statusMessage: String? = nil
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(pattern.title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(CortexTheme.textPrimary)
                        
                        Text("Score: \(pattern.automationScore)/100")
                            .font(.system(size: 10, weight: .bold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(CortexTheme.emeraldGreen.opacity(0.12))
                            .foregroundColor(CortexTheme.emeraldGreen)
                            .clipShape(Capsule())
                    }
                    
                    Text("Executable Automation SOP, Pipeline Flowchart & Script")
                        .font(.system(size: 11))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
            
            // Tab Selector
            HStack(spacing: 6) {
                ForEach(PlaybookTab.allCases, id: \.self) { tab in
                    let isSelected = selectedTab == tab
                    Button {
                        selectedTab = tab
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(isSelected ? CortexTheme.deepInk : Color(red: 0.94, green: 0.95, blue: 0.97))
                            .foregroundColor(isSelected ? .white : CortexTheme.textPrimary)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                
                Spacer()
                
                if let status = statusMessage {
                    Text(status)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(CortexTheme.emeraldGreen)
                        .transition(.opacity)
                }
            }
            
            Divider().opacity(0.5)
            
            // Tab Content
            switch selectedTab {
            case .script:
                scriptTabView
            case .diagram:
                diagramTabView
            case .sop:
                sopTabView
            }
            
            Divider().opacity(0.5)
            
            // Footer
            HStack {
                Text("\(String(format: "%.1f", pattern.estimatedMonthlySavingsHours))h/month saved")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.emeraldGreen)
                
                Text("· $\(Int(pattern.estimatedMonthlyDollarSavings))/mo projected value")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(CortexTheme.textSecondary)
                
                Spacer()
                
                Button("Close") { dismiss() }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(CortexTheme.textSecondary)
            }
        }
        .padding(20)
        .frame(width: 720, height: 600)
        .background(Color.white)
    }
    
    // MARK: - Script Tab View
    
    private var scriptTabView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "terminal.fill")
                        .font(.system(size: 11))
                        .foregroundColor(CortexTheme.textSecondary)
                    Text(pattern.scriptFileName)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(CortexTheme.slateHeading)
                    
                    Text("Zsh / Bash Script")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(red: 0.93, green: 0.94, blue: 0.96))
                        .clipShape(Capsule())
                }
                
                Spacer()
                
                // Action Buttons: Run in Terminal + Open in Editor + Copy Script
                HStack(spacing: 8) {
                    Button {
                        executeInTerminal(script: pattern.executableScript, name: pattern.scriptFileName)
                        showStatus("⚡ Script Launched in Terminal!")
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "play.fill")
                            Text("Run in Terminal")
                        }
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(CortexTheme.deepInk)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        openInEditor(script: pattern.executableScript, name: pattern.scriptFileName)
                        showStatus("📂 Opened in Editor!")
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "square.and.pencil")
                            Text("Open in Editor")
                        }
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(red: 0.93, green: 0.94, blue: 0.96))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(pattern.executableScript, forType: .string)
                        copied = true
                        showStatus("✓ Script Copied to Clipboard!")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            Text(copied ? "Copied" : "Copy Script")
                        }
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(red: 0.93, green: 0.94, blue: 0.96))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            
            // Dark Syntax Terminal Card
            ScrollView {
                HStack(alignment: .top, spacing: 12) {
                    // Line numbers
                    let lines = pattern.executableScript.components(separatedBy: .newlines)
                    VStack(alignment: .trailing, spacing: 3) {
                        ForEach(0..<lines.count, id: \.self) { i in
                            Text("\(i + 1)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(Color(red: 0.45, green: 0.50, blue: 0.58))
                        }
                    }
                    .frame(width: 24)
                    
                    // Code content
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(0..<lines.count, id: \.self) { i in
                            Text(lines[i].isEmpty ? " " : lines[i])
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(Color(red: 0.90, green: 0.93, blue: 0.96))
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 0.11, green: 0.13, blue: 0.17))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
        }
    }
    
    // MARK: - Diagram Tab View
    
    private var diagramTabView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("PIPELINE FLOW & INTER-STAGE DEPENDENCIES")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.0)
                    .foregroundColor(CortexTheme.textMuted)
                
                VStack(spacing: 0) {
                    ForEach(Array(pattern.workflowSteps.enumerated()), id: \.element.id) { idx, step in
                        clearStageRow(index: idx + 1, step: step, isLast: idx == pattern.workflowSteps.count - 1)
                    }
                }
                
                Divider().opacity(0.5).padding(.vertical, 4)
                
                // Copyable Mermaid Block
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("MERMAID ARCHITECTURE CODE")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(CortexTheme.textMuted)
                        Spacer()
                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(pattern.mermaidDiagram, forType: .string)
                            showStatus("✓ Mermaid Diagram Copied!")
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "doc.on.doc")
                                Text("Copy Mermaid Code")
                            }
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(CortexTheme.synapseViolet)
                        }
                        .buttonStyle(.plain)
                    }
                    
                    Text(pattern.mermaidDiagram)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(CortexTheme.slateHeading)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(red: 0.95, green: 0.96, blue: 0.97))
                        .cornerRadius(6)
                }
            }
            .padding(.vertical, 4)
        }
    }
    
    // MARK: - SOP Tab View
    
    private var sopTabView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // Feasibility Card
                VStack(alignment: .leading, spacing: 6) {
                    Text("AUTOMATION FEASIBILITY & RATIONALE")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textMuted)
                    
                    Text(pattern.worthAutomatingReason)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(CortexTheme.textPrimary)
                        .lineSpacing(3)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 0.97, green: 0.98, blue: 0.99))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 1))
                
                // Instructions Card
                VStack(alignment: .leading, spacing: 8) {
                    Text("DEPLOYMENT & RUNTIME INSTRUCTIONS")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textMuted)
                    
                    VStack(alignment: .leading, spacing: 6) {
                        instructionBullet(step: "1", title: "Target Workspace", desc: "Script is tailored for \(pattern.sourceApp) and runs automatically in ~/Workspace/Second Brain.")
                        instructionBullet(step: "2", title: "Continuous Monitoring", desc: "Background file-watcher daemon triggers on any modified code and compiles targets.")
                        instructionBullet(step: "3", title: "Native macOS Notification", desc: "Results surface directly via Cortex OS HUD notifications on test pass or failure.")
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CortexTheme.cardBorder, lineWidth: 1))
            }
            .padding(.vertical, 4)
        }
    }
    
    @ViewBuilder
    private func instructionBullet(step: String, title: String, desc: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(step)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .frame(width: 18, height: 18)
                .background(CortexTheme.deepInk)
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                Text(desc)
                    .font(.system(size: 11))
                    .foregroundColor(CortexTheme.textSecondary)
            }
        }
    }
    
    @ViewBuilder
    private func clearStageRow(index: Int, step: WorkflowStep, isLast: Bool) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("\(index)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
                    .frame(width: 24, height: 24)
                    .background(stageColor(step.phase))
                    .clipShape(Circle())
                
                Text(step.phase.rawValue.uppercased())
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .foregroundColor(stageColor(step.phase))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(stageColor(step.phase).opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                
                Text(step.title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                Spacer()
                
                Text("\(step.typicalDurationSecs)s")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(CortexTheme.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color(red: 0.93, green: 0.94, blue: 0.96))
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(CortexTheme.cardBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.015), radius: 2, y: 1)
            
            HStack {
                Text(step.detail)
                    .font(.system(size: 11))
                    .foregroundColor(CortexTheme.textSecondary)
                Spacer()
            }
            .padding(.leading, 48)
            .padding(.top, 4)
            .padding(.bottom, isLast ? 4 : 8)
            
            if !isLast {
                HStack {
                    VStack(spacing: 2) {
                        Rectangle()
                            .fill(CortexTheme.cardBorder)
                            .frame(width: 2, height: 10)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundColor(CortexTheme.textMuted)
                    }
                    .frame(width: 24)
                    Spacer()
                }
                .padding(.bottom, 6)
            }
        }
    }
    
    private func stageColor(_ phase: WorkflowStep.WorkflowPhase) -> Color {
        switch phase {
        case .trigger: return CortexTheme.signalBlue
        case .input: return CortexTheme.synapseViolet
        case .processing: return CortexTheme.amberWarning
        case .waiting: return CortexTheme.coralRed
        case .output: return CortexTheme.emeraldGreen
        }
    }
    
    private func showStatus(_ msg: String) {
        withAnimation {
            statusMessage = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            withAnimation {
                statusMessage = nil
            }
        }
    }
    
    private func executeInTerminal(script: String, name: String) {
        let fileManager = FileManager.default
        let cortexDir = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".cortex/scripts")
        try? fileManager.createDirectory(at: cortexDir, withIntermediateDirectories: true)
        let scriptFile = cortexDir.appendingPathComponent(name)
        try? script.write(to: scriptFile, atomically: true, encoding: .utf8)
        try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptFile.path)
        
        let appleScript = """
        tell application "Terminal"
            activate
            do script "cd '\(NSHomeDirectory())/Workspace/Second Brain' && bash '\(scriptFile.path)'"
        end tell
        """
        if let nsScript = NSAppleScript(source: appleScript) {
            var error: NSDictionary?
            nsScript.executeAndReturnError(&error)
        }
    }
    
    private func openInEditor(script: String, name: String) {
        let fileManager = FileManager.default
        let cortexDir = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".cortex/scripts")
        try? fileManager.createDirectory(at: cortexDir, withIntermediateDirectories: true)
        let scriptFile = cortexDir.appendingPathComponent(name)
        try? script.write(to: scriptFile, atomically: true, encoding: .utf8)
        try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptFile.path)
        NSWorkspace.shared.open(scriptFile)
    }
}
