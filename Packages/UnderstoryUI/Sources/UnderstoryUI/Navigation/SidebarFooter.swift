// Says which computers are out of reach, and holds what is not about any one thread.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct SidebarFooter: View {
    let model: HostModel
    let connect: () -> Void
    @State private var showsSettings = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(model.computers.filter { $0.status == .offline || $0.isRefused }) { computer in
                button("\(computer.name) cannot be reached", hint: "Tries again") { computer.reconnect() }
            }
            if model.isPractising { button("Stop Practising") { model.stopPractising() } }
            if ThisDevice.isTouch {
                button("Connect a Computer", action: connect)
                button("Settings") { showsSettings = true }
            }
        }
        .padding(.horizontal, PoiseSpacing.step * 2)
        .sheet(isPresented: $showsSettings) {
            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button("Done") { showsSettings = false }.buttonStyle(.understory(.quiet))
                }
                SettingsPage(model: model)
            }
            .background(Color.poiseGround)
        }
    }

    private func button(_ title: String, hint: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(PoiseTypography.label).foregroundStyle(Color.poiseInk).multilineTextAlignment(.leading)
                .padding(.horizontal, PoiseSpacing.gutter)
                .frame(maxWidth: .infinity, minHeight: ThisDevice.target, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint ?? "")
    }
}
