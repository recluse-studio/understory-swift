// Asks whether a new device may use this computer. Shown above everything until it is answered.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct AskingDeviceNotice: View {
    let device: AskingDevice
    let computer: ComputerModel

    var body: some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
            Text("\(device.name) at \(device.address) wants to use \(computer.name).")
                .font(PoiseTypography.reading).foregroundStyle(Color.poiseBone)
                .fixedSize(horizontal: false, vertical: true)
            Text("Allow it only if it is yours. It can start agents and read their work.")
                .font(PoiseTypography.label).foregroundStyle(Color.poiseInk)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: PoiseSpacing.gutter) {
                Button("Allow \(device.name)") { computer.tell(.allow(device.id, true)) }
                    .buttonStyle(.understory(.primary))
                Button("Decline") { computer.tell(.allow(device.id, false)) }.buttonStyle(.understory())
            }
        }
        .padding(PoiseSpacing.gutter)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.poiseLift, in: RoundedRectangle(cornerRadius: PoiseRadius.panel))
        .padding(PoiseSpacing.gutter)
        .accessibilityElement(children: .contain)
    }
}
