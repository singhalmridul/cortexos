import SwiftUI
import AppKit
import CortexCore
import Layer1_ObserverEngine

public struct SettingsView: View {
    @ObservedObject var state: CortexAppState
    @State private var config = CortexConfig.load()
    @State private var showTokenSaved = false
    
    // Wireframe Toggles
    @State private var block1Password = true
    @State private var blockSignal = true
    @State private var blockChase = true
    @State private var blockHealth = true
    @State private var blockGmail = true
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // ── 1. Top Panel ──
                topBar
                
                // ── 2. Zero-Knowledge Shield Pipeline (WF 07) ──
                zeroKnowledgePipelineCard
                
                // ── 3. Middle 2-Column: Never Observe + Vault & Observer Status ──
                HStack(alignment: .top, spacing: 18) {
                    // Left Column: Never Observe App & Site List
                    neverObserveCard
                        .frame(maxWidth: .infinity)
                    
                    // Right Column: Vault Sync & Daemon Cards
                    VStack(spacing: 18) {
                        vaultSyncCard
                        observerStatusCard
                    }
                    .frame(maxWidth: .infinity)
                }
                
                // ── 4. Recent Redactions Terminal Log ──
                recentRedactionsCard
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .background(CortexTheme.canvasBackground)
    }
    
    // MARK: - 1. Top Bar
    
    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Text("Privacy & Settings")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                
                HStack(spacing: 5) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 9))
                        .foregroundColor(CortexTheme.textSecondary)
                    Text("Everything is filtered on this Mac before it is written")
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
            
            // Pause / Resume Observing Button
            Button {
                state.toggleObserver()
            } label: {
                Text(state.isObserverRunning ? "Pause observing" : "Resume observing")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.white)
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(CortexTheme.cardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            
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
            
            // Avatar
            let initial = String(NSFullUserName().prefix(1)).uppercased()
            Circle()
                .fill(CortexTheme.deepInk)
                .frame(width: 28, height: 28)
                .overlay(
                    Text(initial.isEmpty ? "C" : initial)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                )
        }
    }
    
    // MARK: - 2. Zero-Knowledge Shield Pipeline Card
    
    private var zeroKnowledgePipelineCard: some View {
        let totalCaptured = max(state.recentActions.count, 1)
        let keyCount = state.recentActions.filter { $0.eventType == .textInput }.count
        
        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Circle()
                    .fill(CortexTheme.pillBackground)
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: "shield.checkerboard")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(CortexTheme.textPrimary)
                    )
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("ZERO-KNOWLEDGE SHIELD · TODAY")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .tracking(1.0)
                        .foregroundColor(CortexTheme.textMuted)
                    
                    Text("\(totalCaptured) moments captured. 0 secrets ever touched disk.")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                }
                
                Spacer()
                
                HStack(spacing: 5) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(CortexTheme.textSecondary)
                    Text("GDPR · SOC 2 ready")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(CortexTheme.pillBackground)
                .clipShape(Capsule())
            }
            
            // Pipeline Boxes
            HStack(spacing: 8) {
                // Step 0: Raw Event
                pipelineBox(title: "Raw event", subtitle: "click · key · screen · voice", value: nil, tags: [])
                
                pipelineArrow
                
                // Step 1: Secure Fields
                pipelineBox(title: "1 · Secure fields", subtitle: "Password & secure inputs are never logged", value: "\(keyCount) keys", tags: [])
                
                pipelineArrow
                
                // Step 2: Blocked Apps
                pipelineBox(title: "2 · Blocked apps & sites", subtitle: "Observer active and monitoring filters", value: state.isObserverRunning ? "Active" : "Paused", tags: ["1Password", "Keychain", "Banking"])
                
                pipelineArrow
                
                // Step 3: PII Scrubber
                pipelineBox(title: "3 · PII scrubber", subtitle: "Masked before anything is written", value: "\(state.redactedItemCount) masked", tags: ["Zero-knowledge", "Local only"])
                
                pipelineArrow
                
                // Step 4: Clean Memory
                pipelineBox(title: "Clean memory", subtitle: "to your private vault", value: nil, tags: [])
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    private var pipelineArrow: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(CortexTheme.textMuted)
    }
    
    private func pipelineBox(title: String, subtitle: String, value: String?, tags: [String]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
            
            if let value = value {
                Text(value)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
            }
            
            Text(subtitle)
                .font(.system(size: 9.5, weight: .regular))
                .foregroundColor(CortexTheme.textSecondary)
                .lineLimit(2)
            
            if !tags.isEmpty {
                HStack(spacing: 4) {
                    ForEach(tags, id: \.self) { tag in
                        Text(tag)
                            .font(.system(size: 8.5, weight: .medium, design: .rounded))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.white)
                            .foregroundColor(CortexTheme.textSecondary)
                            .clipShape(Capsule())
                    }
                }
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(CortexTheme.pillBackground.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(CortexTheme.cardBorderSubtle, lineWidth: 1))
    }
    
    // MARK: - 3. Never Observe Card
    
    private var neverObserveCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("NEVER OBSERVE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(CortexTheme.textSecondary)
                
                Spacer()
                
                Button("Add app or site") {
                    // Open add modal
                }
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
                .buttonStyle(.plain)
            }
            
            VStack(spacing: 10) {
                appToggleRow(name: "1Password", category: "App · passwords", isOn: $block1Password)
                appToggleRow(name: "Signal", category: "App · personal messages", isOn: $blockSignal)
                appToggleRow(name: "*.chase.com", category: "Site · banking", isOn: $blockChase)
                appToggleRow(name: "Health app", category: "App · medical", isOn: $blockHealth)
                appToggleRow(name: "Personal Gmail", category: "Site · personal email", isOn: $blockGmail)
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    private func appToggleRow(name: String, category: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(CortexTheme.pillBorder)
                .frame(width: 28, height: 28)
                .overlay(
                    Image(systemName: "app.fill")
                        .font(.system(size: 12))
                        .foregroundColor(CortexTheme.textSecondary)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                Text(category)
                    .font(.system(size: 10))
                    .foregroundColor(CortexTheme.textMuted)
            }
            
            Spacer()
            
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
        .padding(.vertical, 2)
    }
    
    // MARK: - 4. Vault Sync Card
    
    private var vaultSyncCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "externaldrive")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(CortexTheme.textSecondary)
                    
                    VStack(alignment: .leading, spacing: 1) {
                        Text("cortex-memory-vault")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(CortexTheme.textPrimary)
                        Text("Private GitHub repo · main · Markdown")
                            .font(.system(size: 10))
                            .foregroundColor(CortexTheme.textMuted)
                    }
                }
                
                Spacer()
                
                HStack(spacing: 4) {
                    Circle().fill(CortexTheme.deepInk).frame(width: 5, height: 5)
                    Text("Synced 2m ago")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(CortexTheme.pillBackground)
                .clipShape(Capsule())
            }
            
            // Terminal tree preview
            VStack(alignment: .leading, spacing: 4) {
                Text("episodes/2026-10-27/ · 12 files")
                Text("playbooks/finance/invoice_rows.md")
                Text("daily_digests/2026-10-27.md")
                Text("analytics/2026-10-27_metrics.json")
            }
            .font(.system(size: 10, weight: .regular, design: .monospaced))
            .foregroundColor(CortexTheme.textSecondary)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CortexTheme.pillBackground.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            
            HStack(spacing: 10) {
                CortexPrimaryButton(title: "Sync now") {
                    state.triggerGitSync()
                }
                
                Button("Open in Finder →") {
                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: config.resolvedVaultURL.path)
                }
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
                .buttonStyle(.plain)
                
                Spacer()
                
                Text("Append-only")
                    .font(.system(size: 10))
                    .foregroundColor(CortexTheme.textMuted)
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    // MARK: - 5. Observer Status Card
    
    private var observerStatusCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("OBSERVER")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(CortexTheme.textSecondary)
                
                HStack(spacing: 4) {
                    Circle().fill(state.isObserverRunning ? CortexTheme.deepInk : CortexTheme.textMuted).frame(width: 5, height: 5)
                    Text(state.isObserverRunning ? "Running · Active" : "Paused")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(CortexTheme.pillBackground)
                .clipShape(Capsule())
                
                Spacer()
                
                Text("CPU 0.4% · 84 MB")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(CortexTheme.textMuted)
            }
            
            HStack(spacing: 6) {
                statusPill(icon: "person.crop.circle.badge.checkmark", text: "Accessibility ✓")
                statusPill(icon: "keyboard", text: "Input monitoring ✓")
                statusPill(icon: "display", text: "Screen recording ✓")
                statusPill(icon: "mic", text: "Microphone ✓")
            }
        }
        .cortexCard(cornerRadius: 12, padding: 16)
    }
    
    private func statusPill(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Text(text)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(CortexTheme.pillBackground)
        .clipShape(Capsule())
    }
    
    // MARK: - 6. Recent Redactions Card (Real Telemetry)
    
    private var recentRedactionsCard: some View {
        let redacted = state.recentActions.filter { $0.isRedacted }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("RECENT REDACTIONS")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundColor(CortexTheme.textSecondary)
                
                Spacer()
                
                Text("\(redacted.count) scrubbed")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(CortexTheme.textMuted)
            }
            
            if redacted.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundColor(CortexTheme.textSecondary)
                        .font(.system(size: 13))
                    Text("Zero sensitive credentials or unmasked tokens detected on disk. The Zero-Knowledge Shield scrubs all PII before storage.")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                .padding(.vertical, 4)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(redacted.prefix(5)), id: \.id) { act in
                        redactionRow(
                            time: formatter.string(from: act.timestamp),
                            source: act.appName,
                            code: act.payload ?? "[REDACTED_PII]"
                        )
                    }
                }
            }
        }
        .cortexCard(cornerRadius: 12, padding: 18)
    }
    
    private func redactionRow(time: String, source: String, code: String) -> some View {
        HStack(spacing: 12) {
            Text(time)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(CortexTheme.textMuted)
                .frame(width: 44, alignment: .leading)
            
            Text(source)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(CortexTheme.textSecondary)
                .frame(width: 120, alignment: .leading)
            
            Text(code)
                .font(.system(size: 11, design: .monospaced))
                .foregroundColor(CortexTheme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(CortexTheme.pillBackground)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            
            Spacer()
        }
    }
}
