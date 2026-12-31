// Connects this device to a computer with the code that computer shows.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ConnectComputerView: View {
    let model: HostModel
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    private var code: PairingCode? { PairingCode(text: text) }

    var body: some View {
        SheetFrame(title: "Connect a computer", doneTitle: "Close", onDone: { dismiss() }) {
            Text(
                "On that computer, open Understory's settings and choose Pair a device. On Linux, run understory pair."
            )
            .font(PoiseTypography.reading).foregroundStyle(Color.poiseInk)
            .fixedSize(horizontal: false, vertical: true)
            #if os(iOS)
                PairingScanner { text = $0 }
            #endif
            PoiseField("Pairing code", text: $text)
            if !text.isEmpty, code == nil {
                Text("That code is not complete yet.").font(PoiseTypography.label).foregroundStyle(Color.poiseMid)
            }
            Button("Connect", action: connect).buttonStyle(.understory(.primary)).disabled(code == nil)
            if !model.pairedComputers.isEmpty {
                PoiseSectionHeader("Connected before")
                ForEach(model.pairedComputers) { computer in
                    PoiseActionRow(
                        computer.name, hint: "Forgetting it removes it from this \(ThisDevice.name) only.",
                        buttonTitle: "Forget"
                    ) { model.forget(computer) }
                }
            }
        }
    }

    private func connect() {
        guard let code else { return }
        model.connect(code)
        dismiss()
    }
}
