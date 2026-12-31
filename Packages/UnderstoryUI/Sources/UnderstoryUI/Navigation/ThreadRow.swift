// Shows one thread in the sidebar: its title, project, computer and status in words.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadRow: View {
    let entry: ThreadGroups.Entry
    let isSelected: Bool
    let drawsAttention: Bool
    let showsComputer: Bool
    let action: () -> Void

    private var place: String { showsComputer ? "\(entry.project) · \(entry.computer)" : entry.project }
    private var isQuiet: Bool { entry.summary.status == .settled }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: PoiseSpacing.step) {
                Text(entry.summary.title)
                    .font(PoiseTypography.reading)
                    .foregroundStyle(isQuiet ? Color.poiseMid : isSelected ? Color.poiseBone : Color.poiseInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: PoiseSpacing.step * 2) {
                    ThreadStatusMark(entry.summary.status, breathes: drawsAttention)
                    Text(place).font(PoiseTypography.label).foregroundStyle(Color.poiseMid).lineLimit(1)
                    Spacer(minLength: 0)
                    if entry.summary.isPinned {
                        Text("Pinned").font(PoiseTypography.label).foregroundStyle(Color.poiseMid)
                    }
                }
            }
            .padding(.horizontal, PoiseSpacing.gutter)
            .padding(.vertical, PoiseSpacing.step * 2)
            .frame(maxWidth: .infinity, minHeight: ThisDevice.target, alignment: .leading)
            .background(isSelected ? Color.poiseRise : .clear, in: RoundedRectangle(cornerRadius: PoiseRadius.key))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityLabel("\(entry.summary.title), \(entry.summary.status.word), \(place)")
        .accessibilityAction(.default, action)
    }
}
