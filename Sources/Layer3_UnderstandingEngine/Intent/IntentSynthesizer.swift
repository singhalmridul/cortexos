import Foundation
import CortexCore

/// Synthesizes high-level intent, active purpose, and blockers from raw low-level actions.
/// Provides smart context resumption hints when returning to a task.
public struct IntentSynthesizer {
    
    public static func synthesize(actions: [ObservedAction]) -> InferredIntent {
        guard !actions.isEmpty else {
            return InferredIntent(
                primaryGoal: "Idle / Awaiting Activity",
                activeTask: "System standing by",
                status: .completed
            )
        }
        
        // 1. Collect Key Entities (Apps, Files, Topics)
        var entitySet: Set<String> = []
        for a in actions {
            if !a.appName.isEmpty && a.appName != "System" {
                entitySet.insert(a.appName)
            }
            if a.windowTitle.contains(".swift") || a.windowTitle.contains(".md") || a.windowTitle.contains(".json") {
                let parts = a.windowTitle.components(separatedBy: " — ")
                if let file = parts.last?.trimmingCharacters(in: .whitespaces) {
                    entitySet.insert(file)
                }
            }
        }
        
        // 2. Identify Blockers and Friction
        var blockers: [String] = []
        for a in actions {
            if let f = a.frictionFlag {
                blockers.append(f)
            }
            if let p = a.payload, p.contains("error:") || p.contains("Fatal error") || p.contains("crash") {
                let cleanErr = p.components(separatedBy: "\n").first ?? p
                blockers.append(cleanErr)
            }
        }
        
        // 3. Infer Primary Goal and Active Task
        let primaryApp = actions.map { $0.appName }.mostFrequent() ?? "System"
        
        let primaryGoal: String
        let activeTask: String
        let status: GoalStatus
        let resumeHint: String
        
        // Extract clean file name and project if available
        var extractedFile: String? = nil
        var extractedProject: String? = nil
        for a in actions.reversed() {
            let win = a.windowTitle
            if win.contains(" — ") {
                let parts = win.components(separatedBy: " — ")
                if parts.count >= 2 {
                    extractedProject = parts[0].trimmingCharacters(in: .whitespaces)
                    extractedFile = parts[1].trimmingCharacters(in: .whitespaces)
                    break
                }
            } else if win.contains(".swift") || win.contains(".md") || win.contains(".json") || win.contains(".py") {
                extractedFile = win.components(separatedBy: "/").last?.trimmingCharacters(in: .whitespaces)
                break
            }
        }
        
        if let file = extractedFile, !file.isEmpty {
            let projStr = extractedProject != nil ? " in \(extractedProject!)" : ""
            if file.contains("AudioObserver") {
                primaryGoal = "Developing Audio Observer & Speech Engine\(projStr)"
            } else if file.contains("DataEngine") || file.contains("EventStorage") {
                primaryGoal = "Building Data Engine & Storage\(projStr)"
            } else {
                primaryGoal = "Working on \(file)\(projStr)"
            }
            activeTask = "Implementing and refining \(file)"
            status = blockers.isEmpty ? .inProgress : .blocked
            resumeHint = "Jump right back into \(file)\(projStr) in your editor."
        } else if primaryApp.contains("Chrome") || primaryApp.contains("Safari") || primaryApp.contains("Arc") {
            var site = "Web Resources"
            for a in actions.reversed() {
                let p = a.payload ?? ""
                if p.contains("chatgpt.com") { site = "ChatGPT"; break }
                else if p.contains("github.com") { site = "GitHub"; break }
                else if p.contains("stackoverflow.com") { site = "Stack Overflow"; break }
            }
            primaryGoal = "Online Research & Problem Solving"
            activeTask = "Reviewing technical references on \(site)"
            status = .inProgress
            resumeHint = "Resume your research on \(site) in \(primaryApp)."
        } else if primaryApp.contains("Terminal") || primaryApp.contains("iTerm") {
            primaryGoal = "Command Line & Verification"
            activeTask = "Running build and test commands in Terminal"
            status = blockers.isEmpty ? .inProgress : .blocked
            resumeHint = "Return to Terminal to run your next command."
        } else {
            primaryGoal = "Active Workspace Session"
            activeTask = "Working in \(primaryApp)"
            status = .inProgress
            resumeHint = "Continue your work in \(primaryApp)."
        }
        
        return InferredIntent(
            primaryGoal: primaryGoal,
            activeTask: activeTask,
            status: status,
            keyEntities: Array(entitySet),
            blockers: Array(Set(blockers)).prefix(3).map { $0 },
            contextResumeHint: resumeHint
        )
    }
}

private extension Array where Element: Hashable {
    func mostFrequent() -> Element? {
        let counts = reduce(into: [:]) { $0[$1, default: 0] += 1 }
        return counts.max(by: { $0.value < $1.value })?.key
    }
}
