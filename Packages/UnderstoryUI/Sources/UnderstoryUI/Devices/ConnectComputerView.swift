// Lists the computers on this network that run Understory, each with one button that connects it.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ConnectComputerView: View {
    let model: HostModel
    @State private var address = ""
    @Environment(\.dismiss) private var dismiss

    private var finder: ComputerFinder { model.finder }
    private var typed: FoundHost? { FoundHost(typed: address) }
    /// Computers this app already uses are not offered again.
    private var found: [FoundHost] {
        finder.found.filter { host in !model.computers.contains { $0.hostID == host.id } }
    }

    var body: some View {
        SheetFrame(title: "Connect a computer", doneTitle: "Close", onDone: { dismiss() }) {
            if found.isEmpty {
                Text(
                    finder.isBlocked
                        ? "This \(ThisDevice.name) does not let Understory look on the network. Allow Local Network for it in Settings, or type an address below."
                        : "Looking for computers on this network. Open Understory on your Mac, or run understory allow on Linux."
                )
                .font(PoiseTypography.reading).foregroundStyle(Color.poiseInk)
                .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(found) { host in
                PoiseActionRow(host.name, buttonTitle: "Connect") { connect(host) }
            }
            PoiseSectionHeader("Not listed")
            PoiseField("Its address", text: $address)
            Button("Connect to Address") { if let typed { connect(typed) } }
                .buttonStyle(.understory()).disabled(typed == nil)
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
        .task { await finder.look() }
    }

    private func connect(_ host: FoundHost) {
        model.connect(host)
        dismiss()
    }
}
