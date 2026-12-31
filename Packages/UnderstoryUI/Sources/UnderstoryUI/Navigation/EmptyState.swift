// Says what is missing before a thread can start, and offers the next step.
import PoiseKit
import SwiftUI
import UnderstoryKit

enum EmptyState {
    static let noComputer = PoiseEmptyStateContent(
        title: "No computer yet",
        message: "Agents run on your Mac or Linux computer. Connect one with the code it shows.",
        actionTitle: "Connect a Computer")
    static let noProject = PoiseEmptyStateContent(
        title: "No project yet", message: "Add a project folder. Agents work inside it.", actionTitle: "Add Project")

    static func noAgent(on computer: String) -> PoiseEmptyStateContent {
        PoiseEmptyStateContent(
            title: "No agent is ready on \(computer)",
            message: "Run one of these commands there, then check again.", actionTitle: "Check Again")
    }
}

/// Lists what to run for each agent that is not ready. Any one of them is enough.
struct AgentFixes: View {
    let computer: ComputerModel

    var body: some View {
        VStack(spacing: PoiseSpacing.gutter) {
            PoiseEmptyState(EmptyState.noAgent(on: computer.name)) { Task { await computer.readAgents() } }
            ForEach(computer.agents) { agent in
                if let fix = agent.fix { CodeBlock(code: fix, language: agent.name) }
            }
        }
    }
}
