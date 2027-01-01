// Names the open thread, says where it works, and holds what can be done to it.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadHeader: View {
    let thread: ThreadState
    let computer: ComputerModel
    let ref: ThreadRef
    let isNarrow: Bool
    let showsComputer: Bool
    let find: () -> Void
    let showChanges: () -> Void
    let onDelete: () -> Void

    private var place: String {
        let project =
            computer.projects.first { $0.id == thread.project }?.name ?? URL(filePath: thread.project).lastPathComponent
        return [project, thread.branch, showsComputer ? computer.name : nil].compactMap(\.self).joined(separator: " · ")
    }

    var body: some View {
        let layout =
            isNarrow
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: PoiseSpacing.gutter))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(thread.title).font(PoiseTypography.sectionTitle).foregroundStyle(Color.poiseBone).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Text("\(thread.status.word) · \(place)").font(PoiseTypography.label).foregroundStyle(Color.poiseMid)
                    .lineLimit(1).truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: PoiseSpacing.step) {
                Button("Find", action: find).buttonStyle(.understory(.quiet)).keyboardShortcut("f")
                    .accessibilityLabel("Find in this thread")
                Button("Changes", action: showChanges).buttonStyle(.understory(.quiet))
                    .keyboardShortcut("d", modifiers: [.command, .shift]).accessibilityLabel("Show changed files")
                ThreadMenu(thread: thread, computer: computer, ref: ref, onDelete: onDelete)
            }
            .fixedSize()
            // Lines the first button's words up with the title.
            .padding(.leading, isNarrow ? -PoiseSpacing.gutter : 0)
        }
        .padding(.horizontal, PoiseSpacing.wideGutter)
        .padding(.top, isNarrow ? PoiseSpacing.gutter : 0)
        .frame(minHeight: PoiseSpacing.touch)
    }
}
