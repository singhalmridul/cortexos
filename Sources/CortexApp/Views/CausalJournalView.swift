import SwiftUI
import Layer3_UnderstandingEngine

public struct CausalJournalView: View {
    @ObservedObject var state: CortexAppState
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // Header (WF 05 · Journal)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Journal")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    Text("Causal bug-fix link chains & decision narratives (Trigger ➔ Research ➔ Fix ➔ Outcome)")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                if state.causalChains.isEmpty {
                    emptyState
                } else {
                    LazyVStack(spacing: 16) {
                        ForEach(state.causalChains) { chain in
                            chainCard(chain)
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .background(CortexTheme.canvasBackground)
    }
    
    // MARK: - Chain Card
    
    private func chainCard(_ chain: CausalChain) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: chain.isResolved ? "checkmark.circle.fill" : "hourglass")
                        .foregroundColor(chain.isResolved ? CortexTheme.emeraldGreen : CortexTheme.amberWarning)
                        .font(.system(size: 14))
                    Text(chain.title)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                }
                Spacer()
                CortexPill(
                    text: chain.isResolved ? "RESOLVED" : "IN PROGRESS",
                    tint: chain.isResolved ? CortexTheme.emeraldGreen : CortexTheme.amberWarning
                )
            }
            
            // Causal Narrative Callout
            Text(chain.causalExplanation)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(CortexTheme.textPrimary)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(red: 0.98, green: 0.975, blue: 1.0))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(CortexTheme.synapseViolet.opacity(0.2), lineWidth: 1)
                )
            
            // Horizontal 4-Stage Flow Pipeline (WF 05)
            HStack(spacing: 8) {
                stageBox(label: "TRIGGER", color: CortexTheme.coralRed, app: chain.trigger.appName, desc: chain.trigger.summary)
                Image(systemName: "arrow.right").font(.system(size: 9, weight: .bold)).foregroundColor(CortexTheme.textMuted)
                
                stageBox(label: "RESEARCH", color: CortexTheme.synapseViolet, app: chain.researchSteps.first?.appName ?? "Docs", desc: "Investigated \(max(1, chain.researchSteps.count)) source(s)")
                Image(systemName: "arrow.right").font(.system(size: 9, weight: .bold)).foregroundColor(CortexTheme.textMuted)
                
                stageBox(label: "FIX", color: CortexTheme.signalBlue, app: chain.actionStep?.appName ?? "Code Editor", desc: chain.actionStep?.summary ?? "Committed patch")
                Image(systemName: "arrow.right").font(.system(size: 9, weight: .bold)).foregroundColor(CortexTheme.textMuted)
                
                stageBox(label: "OUTCOME", color: CortexTheme.emeraldGreen, app: chain.outcomeStep?.appName ?? "Terminal", desc: chain.outcomeStep?.summary ?? "Tests passing")
            }
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
    
    private func stageBox(label: String, color: Color, app: String, desc: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 8, weight: .heavy, design: .rounded))
                .foregroundColor(color)
            Text(app)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
                .lineLimit(1)
            Text(desc)
                .font(.system(size: 9.5))
                .foregroundColor(CortexTheme.textSecondary)
                .lineLimit(2)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(color.opacity(0.2), lineWidth: 1)
        )
    }
    
    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "link")
                .font(.system(size: 30))
                .foregroundColor(CortexTheme.textMuted)
            Text("No Causal Chains Assembled Yet")
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
            Text("As you encounter errors in Terminal, research documentation in your browser, and make code changes, Cortex links them together automatically into an engineering decision journal.")
                .font(.system(size: 11))
                .foregroundColor(CortexTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
        }
        .padding(40)
        .frame(maxWidth: .infinity)
        .cortexCard(cornerRadius: 14, padding: 24)
    }
}
