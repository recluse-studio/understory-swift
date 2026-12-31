// Shows a thread's status as a word, so it never depends on colour. Only the longest wait breathes.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadStatusMark: View {
    let status: ThreadStatus
    let breathes: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var began = Date()

    init(_ status: ThreadStatus, breathes: Bool = false) {
        self.status = status
        self.breathes = breathes
    }

    var body: some View {
        if breathes, !reduceMotion {
            TimelineView(.animation(minimumInterval: 1 / 15)) { time in
                // Two quiet seconds first, so a thread just opened does not move at once.
                let seconds = time.date.timeIntervalSince(began) - 2
                word.opacity(
                    PoiseMotion.brightness(
                        seconds: max(0, seconds) + Double(PoiseValues.Time.breath) / 2000, waiting: seconds > 0,
                        reduced: false, highContrast: contrast == .increased))
            }
        } else {
            word
        }
    }

    private var word: some View {
        Text(status.word)
            .font(PoiseTypography.label.weight(status == .waiting ? .bold : .regular))
            .foregroundStyle(
                status == .waiting ? Color.poiseBone : status == .working ? Color.poiseInk : Color.poiseMid
            )
            .fixedSize()
    }
}
