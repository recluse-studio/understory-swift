// Shows code as written, scrolling sideways instead of wrapping, with a way to copy it.
import PoiseKit
import SwiftUI

struct CodeBlock: View {
    let code: String
    var language: String?
    @State private var wasCopied = false
    @Environment(\.foundWords) private var foundWords

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language ?? "Code").font(PoiseTypography.label).foregroundStyle(Color.poiseMid)
                Spacer(minLength: 0)
                Button(wasCopied ? "Copied" : "Copy") {
                    ThisDevice.copy(code)
                    wasCopied = true
                }
                .buttonStyle(.understory(.quiet))
                .accessibilityLabel(wasCopied ? "Copied" : "Copy this code")
                .task(id: wasCopied) {
                    guard wasCopied else { return }
                    try? await Task.sleep(for: .seconds(2))
                    wasCopied = false
                }
            }
            .padding(.leading, PoiseSpacing.gutter)
            ScrollView(.horizontal) {
                Text(AttributedString(code).marking(foundWords))
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(Color.poiseInk)
                    .textSelection(.enabled)
                    .fixedSize()
                    .padding([.horizontal, .bottom], PoiseSpacing.gutter)
            }
            .fadesWhereItScrolls()
        }
        .background(Color.poiseShade, in: RoundedRectangle(cornerRadius: PoiseRadius.panel))
    }
}
