// Lists every surface in the app, each filled the way a person would meet it.
import PoiseKit
import SwiftUI
import UnderstoryKit
import UnderstoryTesting

@testable import UnderstoryUI

enum AppSurface: String, CaseIterable {
    case newThread = "new-thread"
    case threads, thread, approval, question, stopped, changes, settings, asking, devices, connect
    case firstRun = "first-run"
    case undoTurn = "undo-turn"
    case deleteThread = "delete-thread"
    case revokeDevice = "revoke-device"
    case addProject = "add-project"
    case about
    case noComputer = "no-computer"
    case noProject = "no-project"
    case noAgent = "no-agent"
    case offline
    case wrongVersion = "wrong-version"
    case problem

    /// Surfaces that fill a window are also shown narrow. A question stays small.
    var size: CGSize {
        switch self {
        case .undoTurn, .deleteThread, .revokeDevice: CGSize(width: 480, height: 420)
        case .asking, .devices, .connect, .about, .addProject, .firstRun: CGSize(width: 480, height: 640)
        case .threads: CGSize(width: 320, height: 800)
        default: CGSize(width: 1000, height: 800)
        }
    }

    /// The practice scene it is seen in.
    var scene: PracticeScene {
        switch self {
        case .approval: .waitingApproval
        case .question: .waitingQuestion
        case .stopped: .stopped
        case .changes, .undoTurn: .changes
        case .thread: .longThread
        default: .sixThreads
        }
    }

    static let changedFiles = ["Sources/Fleet.swift", "Sources/HarbourView.swift", "Sources/Boats.swift"]

    /// Every contract PoiseKit defines for this surface.
    var problems: [String] {
        switch self {
        case .settings: SettingsContent.budget.problems
        case .firstRun: FirstRunContent.content.problems
        case .undoTurn: UndoTurnConfirmation.content(Self.changedFiles).problems
        case .deleteThread:
            [true, false].flatMap { ThreadMenu.deletion(of: "Harbour", usesWorktree: $0).problems }
        case .revokeDevice: PairedDeviceList.revocation(of: "Pocket iPhone", from: "Studio Mac").problems
        case .noComputer: EmptyState.noComputer.problems
        case .noProject: EmptyState.noProject.problems
        case .noAgent: EmptyState.noAgent(on: "Studio Mac").problems
        case .offline:
            [true, false].flatMap { OfflineState.content("Studio Mac", .offline, isThisComputer: $0).problems }
                + OfflineState.content("Studio Mac", .waiting, isThisComputer: false).problems
        case .wrongVersion:
            [Refusal.updateHost, .updateDevice, .notPaired, .notAllowed].flatMap {
                OfflineState.content("Studio Mac", .refused($0.message), isThisComputer: false).problems
            }
        case .thread: PoiseMenuContract(items: ThreadMenu.Action.allCases.map { .init(title: $0.rawValue) }).problems
        default: []
        }
    }

    @ViewBuilder
    func view(_ model: HostModel, _ computer: ComputerModel, _ ref: ThreadRef) -> some View {
        switch self {
        case .newThread: NewThreadView(model: model, connect: {}, onStart: { _ in })
        case .threads: ThreadSidebar(model: model, selection: .constant(ref), startThread: {}, connect: {})
        case .thread, .approval, .question, .stopped:
            ThreadView(ref: ref, computer: computer, model: model, onDelete: {})
        case .changes:
            if let thread = computer.states[ref.thread] {
                ChangesPanel(thread: thread, ref: ref, computer: computer, drafts: model.drafts, onClose: {})
            }
        case .settings: SettingsPage(model: model)
        case .asking:
            AskingDeviceNotice(device: AskingDevice(name: "Harbour iPhone", address: "192.0.2.7"), computer: computer)
        case .devices: PairedDeviceList(computer: computer)
        case .connect: ConnectComputerView(model: model)
        case .firstRun: PoiseFirstRunView(FirstRunContent.content, presentation: .firstLaunch, onDismiss: {})
        case .undoTurn: UndoTurnConfirmation(files: Self.changedFiles, onCancel: {}, onConfirm: {})
        case .deleteThread:
            PoiseConfirmation(ThreadMenu.deletion(of: "Harbour", usesWorktree: true), onCancel: {}, onConfirm: {})
        case .revokeDevice:
            PoiseConfirmation(
                PairedDeviceList.revocation(of: "Pocket iPhone", from: "Studio Mac"), onCancel: {}, onConfirm: {})
        case .addProject: AddProjectView(computer: computer, onAdd: { _ in })
        case .about: AboutView()
        case .noComputer:
            NewThreadView(
                model: HostModel(computers: [], drafts: model.drafts), connect: {}, onStart: { _ in })
        case .noProject: PoiseEmptyState(EmptyState.noProject, onAction: {})
        case .noAgent: PoiseEmptyState(EmptyState.noAgent(on: "Studio Mac"), onAction: {})
        case .offline, .wrongVersion:
            let status = self == .offline ? HostConnection.Status.offline : .refused(Refusal.updateHost.message)
            PoiseEmptyState(OfflineState.content("Studio Mac", status, isThisComputer: false), onAction: {})
        case .problem: PoiseNotice("Studio Mac cannot be reached, so that was not done.", undoTitle: nil, onDismiss: {})
        }
    }
}
