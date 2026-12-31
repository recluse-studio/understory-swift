// Asks before putting a turn's files back, naming the ones it affects.
import PoiseKit
import SwiftUI

struct UndoTurnConfirmation: View {
    let files: [String]
    let onCancel: () -> Void
    let onConfirm: () -> Void
    private static let mostNamed = 6

    static func content(_ files: [String]) -> PoiseConfirmationContent {
        let named = files.prefix(mostNamed).joined(separator: ", ")
        let more = files.count - mostNamed
        return PoiseConfirmationContent(
            title: "Undo the last turn's changes?",
            consequence: "These files go back to how they were: \(named)\(more > 0 ? ", and \(more) more" : "").",
            recovery: "This cannot be undone. Nothing changes if a file was edited since the turn.",
            confirmTitle: "Undo Turn", cancelTitle: "Keep Changes")
    }

    var body: some View { PoiseConfirmation(Self.content(files), onCancel: onCancel, onConfirm: onConfirm) }
}
