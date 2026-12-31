// Shows a code that lets one more device use this computer.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct PairDeviceSheet: View {
    let computer: ComputerModel
    @State private var code: (text: String, expires: Date)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SheetFrame(title: "Pair a device with \(computer.name)", onDone: { dismiss() }) {
            if let code {
                Text(
                    "On the other device, open Understory and choose Connect a Computer. Scan this, or type the letters."
                )
                .font(PoiseTypography.reading).foregroundStyle(Color.poiseInk)
                .fixedSize(horizontal: false, vertical: true)
                if let square = QRCode(code.text) { QRCodeView(code: square).frame(maxWidth: .infinity) }
                Text(code.text).font(PoiseTypography.control).foregroundStyle(Color.poiseBone).textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                Text("It works once, until \(code.expires.formatted(date: .omitted, time: .shortened)).")
                    .font(PoiseTypography.label).foregroundStyle(Color.poiseMid)
                HStack(spacing: 0) {
                    Button("Copy Code") { ThisDevice.copy(code.text) }.buttonStyle(.understory(.quiet))
                    Button("Make a New Code") { Task { await make() } }.buttonStyle(.understory(.quiet))
                }
            } else {
                Text(computer.problem ?? "Making a code…").font(PoiseTypography.reading)
                    .foregroundStyle(Color.poiseMid)
            }
        }
        .task { await make() }
    }

    private func make() async {
        if case .pairingCode(let text, let expires)? = await computer.ask(.makePairingCode) { code = (text, expires) }
    }
}

/// Dark squares on light, since some cameras cannot read the reverse.
struct QRCodeView: View {
    let code: QRCode
    /// Clear space a camera needs around the squares.
    private static let margin = 4

    var body: some View {
        Canvas { context, size in
            let cells = QRCode.size + Self.margin * 2
            let cell = size.width / CGFloat(cells)
            for row in 0..<QRCode.size {
                for column in 0..<QRCode.size where code.isDark(row: row, column: column) {
                    let place = CGRect(
                        x: CGFloat(column + Self.margin) * cell, y: CGFloat(row + Self.margin) * cell, width: cell,
                        height: cell)
                    context.fill(Path(place), with: .color(.poiseGround), style: FillStyle(antialiased: false))
                }
            }
        }
        .frame(width: 246, height: 246)
        .background(Color.poiseBone)
        .accessibilityElement()
        .accessibilityLabel("Pairing code as a picture to scan")
        .accessibilityAddTraits(.isImage)
    }
}
