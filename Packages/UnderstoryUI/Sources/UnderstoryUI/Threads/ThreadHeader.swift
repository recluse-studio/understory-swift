// Names the open thread, says where it works, and holds what can be done to it.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadHeader: View {
    let thread: ThreadState
    let computer: ComputerModel
    let ref: ThreadRef
    let find: () -> Void
    let onDelete: () -> Void

    private var place: String {
        let project =
            computer.projects.first { $0.id == thread.project }?.name ?? URL(filePath: thread.project).lastPathComponent
        return [project, thread.branch, computer.name].compactMap(\.self).joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .center, spacing: PoiseSpacing.gutter) {
            VStack(alignment: .leading, spacing: 2) {
                Text(thread.title).font(PoiseTypography.sectionTitle).foregroundStyle(Color.poiseBone).lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                Text("\(thread.status.word) · \(place)").font(PoiseTypography.label).foregroundStyle(Color.poiseMid)
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 0)
            Button("Find", action: find).buttonStyle(.understory(.quiet)).keyboardShortcut("f")
                .accessibilityLabel("Find in this thread")
            ThreadMenu(thread: thread, computer: computer, ref: ref, onDelete: onDelete)
        }
        .padding(.horizontal, PoiseSpacing.wideGutter)
        .frame(minHeight: PoiseSpacing.touch)
    }
}
