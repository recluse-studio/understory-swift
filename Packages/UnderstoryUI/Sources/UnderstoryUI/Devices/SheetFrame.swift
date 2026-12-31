// Gives every sheet the same title, margins and way out.
import PoiseKit
import SwiftUI

struct SheetFrame<Content: View>: View {
    let title: String
    var doneTitle = "Done"
    let onDone: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
                    Text(title).font(PoiseTypography.title).foregroundStyle(Color.poiseBone)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    content
                }
                .padding(PoiseSpacing.wideGutter)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer(minLength: 0)
                Button(doneTitle, action: onDone).buttonStyle(.understory()).keyboardShortcut(.cancelAction)
            }
            .padding(PoiseSpacing.gutter)
        }
        .background(Color.poiseOverlay)
        #if os(macOS)
            .frame(minWidth: 340, idealWidth: 460, minHeight: 360, idealHeight: 560)
        #endif
    }
}
