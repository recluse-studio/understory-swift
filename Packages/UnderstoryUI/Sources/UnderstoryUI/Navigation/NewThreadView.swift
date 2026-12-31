// Starts a thread: which project, where it works, and what the agent should do.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct NewThreadView: View {
    let model: HostModel
    let connect: () -> Void
    let onStart: (ThreadRef) -> Void
    @State private var computerID: UUID?
    @State private var projectID: Project.ID?
    @State private var usesWorktree: Bool?
    @State private var choice: AgentChoice?
    @State private var isAddingProject = false

    private var computer: ComputerModel? { model.computer(computerID) ?? model.computers.first }

    var body: some View {
        VStack(spacing: PoiseSpacing.wideGutter) {
            Spacer(minLength: 0)
            if let computer {
                form(computer)
            } else {
                PoiseEmptyState(EmptyState.noComputer, onAction: connect).fixedSize(horizontal: false, vertical: true)
                practice
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: ThreadView.readingWidth)
        .padding(PoiseSpacing.wideGutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.poiseGround)
        .sheet(isPresented: $isAddingProject) {
            if let computer { AddProjectView(computer: computer) { projectID = $0 } }
        }
    }

    private func project(_ computer: ComputerModel) -> Project? {
        computer.projects.first { $0.id == projectID } ?? computer.projects.first
    }

    private var practice: some View {
        Button("Practise First") { model.practise() }.buttonStyle(.understory(.quiet))
            .accessibilityHint("Adds a pretend computer. Nothing it does is real.")
    }

    @ViewBuilder
    private func form(_ computer: ComputerModel) -> some View {
        if !computer.isConnected {
            OfflineState(computer: computer)
        } else if !computer.agents.isEmpty, computer.agents.allSatisfy({ $0.fix != nil }) {
            AgentFixes(computer: computer)
        } else if computer.projects.isEmpty {
            PoiseEmptyState(EmptyState.noProject) { isAddingProject = true }.fixedSize(
                horizontal: false, vertical: true)
            practice
        } else {
            start(on: computer)
        }
    }

    private func start(on computer: ComputerModel) -> some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
            Text("What should the agent do?").font(PoiseTypography.title).foregroundStyle(Color.poiseBone)
                .accessibilityAddTraits(.isHeader)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PoiseSpacing.step * 2) { places(computer) }
                VStack(alignment: .leading, spacing: PoiseSpacing.step * 2) { places(computer) }
            }
            if let project = project(computer) {
                MessageBox(
                    draft: .newThread, drafts: model.drafts, computer: computer,
                    choice: Binding {
                        choice ?? computer.settings.newThread
                    } set: {
                        choice = $0
                    }
                ) { message, _ in await start(message, project, computer) }
            }
        }
    }

    @ViewBuilder
    private func places(_ computer: ComputerModel) -> some View {
        if model.computers.count > 1 {
            ActionMenu(
                computer.name,
                items: model.computers.map { other in
                    PoiseMenuItem(id: other.id.uuidString, title: other.name) { computerID = other.id }
                })
        }
        if let project = project(computer) {
            let recent = computer.projects.prefix(PoiseMenuContract.maxItems)
            ActionMenu(
                "Project: \(project.name)",
                items: recent.map { other in PoiseMenuItem(id: other.id, title: other.name) { projectID = other.id } })
            let isWorktree = usesWorktree ?? computer.settings.usesWorktree
            ActionMenu(
                isWorktree ? "Works in: its own copy" : "Works in: the project folder",
                items: [
                    PoiseMenuItem(title: "Its own copy") { usesWorktree = true },
                    PoiseMenuItem(title: "The project folder") { usesWorktree = false },
                ])
        }
        Button("Add Project") { isAddingProject = true }
            .buttonStyle(.understory(.quiet))
    }

    private func start(_ message: ThreadMessage, _ project: Project, _ computer: ComputerModel) async -> Bool {
        let new = NewThread(
            project: project.id, message: message, choice: choice ?? computer.settings.newThread,
            usesWorktree: usesWorktree ?? computer.settings.usesWorktree)
        guard case .started(let thread)? = await computer.ask(.start(new)) else { return false }
        onStart(ThreadRef(computer: computer.id, thread: thread))
        return true
    }
}
