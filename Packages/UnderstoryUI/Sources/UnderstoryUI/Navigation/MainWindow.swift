// Lays out a window: threads on one side, the chosen one or a new one on the other.
import PoiseKit
import SwiftUI
import UnderstoryKit

public struct MainWindow: View {
    let model: HostModel
    @State private var selection: ThreadRef?
    @State private var columns = NavigationSplitViewVisibility.automatic
    @State private var compactColumn = NavigationSplitViewColumn.sidebar

    @State private var isConnecting = false
    @State private var firstRun: PoiseFirstRunPresentation?

    public init(model: HostModel, opening ref: ThreadRef? = nil) {
        self.model = model
        _selection = State(initialValue: ref)
        _columns = State(initialValue: ref == nil ? .automatic : .detailOnly)
    }

    public var body: some View {
        NavigationSplitView(columnVisibility: $columns, preferredCompactColumn: $compactColumn) {
            ThreadSidebar(model: model, selection: $selection) {
                selection = nil
                compactColumn = .detail
            } connect: {
                isConnecting = true
            }
            .navigationSplitViewColumnWidth(min: 260, ideal: 320, max: 420)
        } detail: {
            VStack(spacing: 0) {
                if let computer = model.computers.first(where: { !$0.asking.isEmpty }),
                    let device = computer.asking.first
                {
                    AskingDeviceNotice(device: device, computer: computer)
                }
                if let problem = model.problem {
                    PoiseNotice(problem, undoTitle: nil, onDismiss: model.dismissProblem)
                        .padding(PoiseSpacing.gutter)
                }
                detail
            }
            .background(Color.poiseGround)
        }
        .preferredColorScheme(.dark)
        .tint(Color.poiseBone)
        .onChange(of: selection) { if selection != nil { compactColumn = .detail } }
        .onChange(of: model.opening, initial: true) {
            guard let ref = model.opening else { return }
            selection = ref
            model.opening = nil
        }
        .focusedSceneValue(\.chosenThread, $selection)
        .focusedSceneValue(\.connectComputer) { isConnecting = true }
        .sheet(isPresented: $isConnecting) { ConnectComputerView(model: model) }
        .poiseFirstRun(FirstRunContent.content, presentation: $firstRun, showOnLaunch: model.greets)
    }

    @ViewBuilder
    private var detail: some View {
        if let ref = selection, let computer = model.computer(ref.computer) {
            ThreadView(ref: ref, computer: computer, model: model) { selection = nil }.id(ref)
        } else {
            NewThreadView(model: model, connect: { isConnecting = true }) { selection = $0 }
        }
    }
}
