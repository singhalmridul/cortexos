import SwiftUI
import CortexCore
import Layer1_ObserverEngine

public struct PrivacyVaultView: View {
    @ObservedObject var state: CortexAppState
    @State private var config = CortexConfig.load()
    @State private var showTokenSaved = false
    @State private var blockKeychain = true
    @State private var blockBitwarden = true
    @State private var block1Password = true
    @State private var blockBanking = true
    
    public init(state: CortexAppState) {
        self.state = state
    }
    
    public var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                // Header (WF 07 · Privacy & Vault)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Privacy & Vault")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundColor(CortexTheme.textPrimary)
                    Text("Zero-knowledge architecture, local-only SQLite encryption, and Git sync")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundColor(CortexTheme.textSecondary)
                }
                
                // Zero-Knowledge Shield Hero Banner
                zeroKnowledgeShieldBanner
                
                // Privacy Telemetry Stats Row
                statsRow
                
                // App Blacklist Toggles
                appBlacklistCard
                
                // Git Vault Sync Card
                gitVaultSyncCard
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 20)
        }
        .background(CortexTheme.canvasBackground)
    }
    
    // MARK: - Zero-Knowledge Shield Banner
    
    private var zeroKnowledgeShieldBanner: some View {
        HStack(spacing: 14) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 28))
                .foregroundColor(CortexTheme.emeraldGreen)
            
            VStack(alignment: .leading, spacing: 3) {
                Text("Zero-Knowledge On-Device Shield Active")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                Text("All OCR, embeddings, meeting audio analysis, and productivity inference execute 100% locally on your Apple Silicon hardware. Zero raw screen images or keystrokes ever leave this device.")
                    .font(.system(size: 11))
                    .foregroundColor(CortexTheme.textSecondary)
            }
            
            Spacer()
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
    
    // MARK: - Stats Row
    
    private var statsRow: some View {
        let count = state.recentActions.count
        return HStack(spacing: 12) {
            statItem(label: "LOCAL DATABASE", value: "\(max(count, 1)) Events", detail: "Tier-1 RAM + Tier-2 SQLite", icon: "cylinder.split.1x2.fill", color: CortexTheme.signalBlue)
            statItem(label: "SCRUBBED PII", value: "\(state.redactedItemCount)", detail: "Zero-knowledge shield masked", icon: "eye.slash.fill", color: CortexTheme.synapseViolet)
            statItem(label: "RETENTION POLICY", value: "30 Days", detail: "Auto-pruning local storage", icon: "clock.arrow.2.circlepath", color: CortexTheme.emeraldGreen)
        }
    }
    
    private func statItem(label: String, value: String, detail: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.system(size: 8, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundColor(CortexTheme.textMuted)
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundColor(color)
            }
            
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundColor(CortexTheme.textPrimary)
            
            Text(detail)
                .font(.system(size: 10, weight: .regular))
                .foregroundColor(CortexTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cortexCard(cornerRadius: 12, padding: 14)
    }
    
    // MARK: - App Blacklist Card
    
    private var appBlacklistCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("AUTOMATIC PROCESS & APPLICATION EXCLUSIONS")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.0)
                .foregroundColor(CortexTheme.textSecondary)
            
            VStack(spacing: 10) {
                toggleRow(title: "1Password & Password Managers", desc: "Instantly drops window titles and keystrokes from 1Password and Bitwarden", isOn: $block1Password)
                Divider().opacity(0.5)
                toggleRow(title: "macOS Keychain & System Prompts", desc: "Bypasses SecurityAgent and system authentication dialogs", isOn: $blockKeychain)
                Divider().opacity(0.5)
                toggleRow(title: "Banking & Financial Web Domains", desc: "Redacts account numbers, routing codes, and Chase/Amex/Stripe panels", isOn: $blockBanking)
            }
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
    
    private func toggleRow(title: String, desc: String, isOn: Binding<Bool>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(CortexTheme.textPrimary)
                Text(desc)
                    .font(.system(size: 10.5))
                    .foregroundColor(CortexTheme.textSecondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
    
    // MARK: - Git Vault Sync Card
    
    private var gitVaultSyncCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("ENCRYPTED GIT VAULT SYNC")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.0)
                    .foregroundColor(CortexTheme.textSecondary)
                Spacer()
                Button {
                    state.triggerGitSync()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                        Text(state.isSyncing ? "Syncing..." : "Sync Now")
                    }
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(CortexTheme.deepInk)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            
            VStack(spacing: 8) {
                HStack {
                    Text("Owner:")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 50, alignment: .leading)
                    TextField("github-username", text: $config.repoOwner)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                }
                
                HStack {
                    Text("Repo:")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 50, alignment: .leading)
                    TextField("cortex-vault", text: $config.repoName)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                }
                
                HStack {
                    Text("Token:")
                        .font(.system(size: 11, weight: .medium))
                        .frame(width: 50, alignment: .leading)
                    SecureField("ghp_xxxx", text: $config.githubToken)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11))
                }
                
                HStack {
                    Spacer()
                    Button {
                        config.save()
                        showTokenSaved = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { showTokenSaved = false }
                    } label: {
                        Text(showTokenSaved ? "Saved ✓" : "Save Credentials")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundColor(CortexTheme.synapseViolet)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .cortexCard(cornerRadius: 14, padding: 18)
    }
}
