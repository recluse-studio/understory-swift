// Shows one step an agent took as a single line that opens in place. A failure is always open.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ActivityLine: View {
    let activity: Activity
    @State private var isOpen = false
    @Environment(\.foundWords) private var foundWords

    private var showsDetail: Bool { !activity.detail.isEmpty && (isOpen || activity.isFailure) }
    private var canOpen: Bool { !activity.detail.isEmpty && !activity.isFailure }

    var body: some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.step) {
            if canOpen {
                Button {
                    isOpen.toggle()
                } label: {
                    line.frame(minHeight: ThisDevice.target).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(activity.title). \(isOpen ? "Hide" : "Show") what it said")
            } else {
                line
            }
            if showsDetail {
                ScrollView(.horizontal) {
                    Text(AttributedString(activity.detail).marking(foundWords))
                        .font(PoiseTypography.label)
                        .foregroundStyle(Color.poiseInk)
                        .textSelection(.enabled)
                        .fixedSize()
                        .padding(PoiseSpacing.gutter)
                }
                .fadesWhereItScrolls()
                .background(Color.poiseShade, in: RoundedRectangle(cornerRadius: PoiseRadius.field))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var line: some View {
        HStack(alignment: .firstTextBaseline, spacing: PoiseSpacing.step * 2) {
            Text(canOpen ? (isOpen ? "−" : "+") : "·").accessibilityHidden(true)
            Text(
                AttributedString(activity.isFailure ? "Failed: \(activity.title)" : activity.title).marking(foundWords)
            )
            .lineLimit(isOpen || activity.isFailure ? nil : 1)
            .truncationMode(.middle)
            .multilineTextAlignment(.leading)
        }
        .font(PoiseTypography.control)
        .foregroundStyle(activity.isFailure ? Color.poiseBone : Color.poiseMid)
    }
}
