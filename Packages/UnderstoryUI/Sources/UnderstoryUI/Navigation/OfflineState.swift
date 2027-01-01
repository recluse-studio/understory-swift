// Says why a computer cannot be used right now, and what to do about it.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct OfflineState: View {
    let computer: ComputerModel

    static func content(_ name: String, _ status: HostConnection.Status, isThisComputer: Bool) -> PoiseEmptyStateContent
    {
        switch status {
        case .refused(let refusal):
            PoiseEmptyStateContent(
                title: "\(name) would not connect", message: refusal.message,
                actionTitle: refusal.needsNewPairing ? "Connect Again" : "Try Again")
        case .waiting:
            PoiseEmptyStateContent(
                title: "Allow this \(ThisDevice.name) on \(name)",
                message: "Open Understory there and press Allow. On Linux, run understory allow.")
        case .connecting, .connected:
            PoiseEmptyStateContent(title: "Connecting to \(name)", message: "This usually takes a moment.")
        case .offline:
            PoiseEmptyStateContent(
                title: "\(name) cannot be reached",
                message: isThisComputer
                    ? "Understory's helper is not running. If you turned it off, turn it on in System Settings, under Login Items."
                    : "Check that it is awake and online, and that Understory is installed there. This reconnects by itself.",
                actionTitle: "Try Again")
        }
    }

    var body: some View {
        PoiseEmptyState(
            Self.content(computer.name, computer.status, isThisComputer: computer.isThisComputer),
            onAction: computer.tryAgain)
    }
}

/// The same in one line, above a thread that can still be read.
struct OfflineLine: View {
    let computer: ComputerModel

    var body: some View {
        let words = OfflineState.content(computer.name, computer.status, isThisComputer: computer.isThisComputer)
        HStack(spacing: PoiseSpacing.gutter) {
            Text("\(words.title). \(words.message)").font(PoiseTypography.label).foregroundStyle(Color.poiseInk)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let action = words.actionTitle {
                Button(action) { computer.tryAgain() }.buttonStyle(.understory(.quiet))
            }
        }
        .padding(.leading, PoiseSpacing.gutter)
        .background(Color.poiseLift, in: RoundedRectangle(cornerRadius: PoiseRadius.field))
        .padding(.horizontal, PoiseSpacing.gutter)
    }
}
