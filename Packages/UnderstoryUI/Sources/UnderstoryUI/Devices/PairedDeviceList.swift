// Lists the devices that may use a computer, and cuts one off at once when asked.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct PairedDeviceList: View {
    let computer: ComputerModel
    @State private var devices: [PairedDevice]?
    @State private var revoking: PairedDevice?
    @Environment(\.dismiss) private var dismiss

    static func revocation(of device: String, from computer: String) -> PoiseConfirmationContent {
        PoiseConfirmationContent(
            title: "Revoke \(device)?", consequence: "It is disconnected from \(computer) at once.",
            recovery: "To use it again, pair it with a new code.", confirmTitle: "Revoke Device",
            cancelTitle: "Keep Device")
    }

    var body: some View {
        SheetFrame(title: "Devices paired with \(computer.name)", onDone: { dismiss() }) {
            if let devices, devices.isEmpty {
                Text("No device is paired yet.").font(PoiseTypography.reading).foregroundStyle(Color.poiseMid)
            }
            ForEach(devices ?? []) { device in
                PoiseActionRow(
                    device.name, hint: "Paired \(device.pairedAt.formatted(date: .abbreviated, time: .omitted))",
                    buttonTitle: "Revoke"
                ) { revoking = device }
            }
        }
        .task { await read() }
        .sheet(item: $revoking) { device in
            PoiseConfirmation(Self.revocation(of: device.name, from: computer.name)) {
                revoking = nil
            } onConfirm: {
                revoking = nil
                Task {
                    await computer.ask(.revoke(device: device.id))
                    await read()
                }
            }
            .presentationBackground(.clear)
        }
    }

    private func read() async {
        if case .devices(let devices)? = await computer.ask(.readDevices) { self.devices = devices }
    }
}
