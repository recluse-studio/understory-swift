// Lists the files a thread changed, and lets a person look, quote or undo.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ChangesPanel: View {
    let thread: ThreadState
    let ref: ThreadRef
    let computer: ComputerModel
    let drafts: DraftStore
    let onClose: () -> Void
    @State private var range = ChangeRange.wholeThread
    @State private var ignoresSpace = false
    @State private var list: ChangeList?
    /// The files Undo Turn would put back, while it asks.
    @State private var undoing: [String]?

    /// The list is read again when any of these change.
    private struct Moment: Equatable {
        let range: ChangeRange
        let isWorking: Bool
        let count: Int
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Changes").font(PoiseTypography.sectionTitle).foregroundStyle(Color.poiseBone)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button("Close", action: onClose).buttonStyle(.understory(.quiet)).accessibilityLabel("Close changes")
            }
            .padding(.leading, PoiseSpacing.gutter)
            .frame(minHeight: PoiseSpacing.touch)
            ScrollView {
                VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
                    controls
                    files
                }
                .padding([.horizontal, .bottom], PoiseSpacing.gutter)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color.poiseGround)
        .task(id: Moment(range: range, isWorking: thread.isWorking, count: thread.items.count)) {
            if case .changes(let list)? = await computer.ask(.readChanges(ref.thread, range)) { self.list = list }
        }
        .sheet(
            isPresented: Binding {
                undoing != nil
            } set: {
                if !$0 { undoing = nil }
            }
        ) {
            UndoTurnConfirmation(files: undoing ?? []) {
                undoing = nil
            } onConfirm: {
                undoing = nil
                computer.tell(.undoTurn(ref.thread))
            }
            .presentationBackground(.clear)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 0) {
            ActionMenu(
                range == .wholeThread ? "Whole thread" : "Last turn",
                items: [
                    PoiseMenuItem(title: "Whole thread") { range = .wholeThread },
                    PoiseMenuItem(title: "Last turn") { range = .lastTurn },
                ])
            Button(ignoresSpace ? "Show Space Changes" : "Hide Space Changes") { ignoresSpace.toggle() }
                .buttonStyle(.understory(.quiet))
            if thread.savedTurn != nil, !thread.isWorking {
                Button("Undo Turn") { askToUndo() }.buttonStyle(.understory(.quiet))
            }
        }
    }

    @ViewBuilder
    private var files: some View {
        if let list, !list.files.isEmpty {
            ForEach(list.files) { file in
                ChangedFileView(
                    file: file, range: range, ignoresSpace: ignoresSpace, ref: ref, computer: computer, drafts: drafts,
                    folder: thread.folder)
            }
        } else if let list {
            Text(list.note ?? (range == .wholeThread ? "No files changed yet." : "The last turn changed no files."))
                .font(PoiseTypography.reading).foregroundStyle(Color.poiseMid)
        }
    }

    private func askToUndo() {
        Task {
            guard case .changes(let turn)? = await computer.ask(.readChanges(ref.thread, .lastTurn)) else { return }
            if turn.files.isEmpty {
                computer.problem = "The last turn changed no files, so there is nothing to undo."
            } else {
                undoing = turn.files.map(\.path)
            }
        }
    }
}
