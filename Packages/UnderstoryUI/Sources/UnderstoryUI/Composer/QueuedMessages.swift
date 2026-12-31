// Lists messages waiting for the current turn to end, each with Send Now and Remove.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct QueuedMessages: View {
    let thread: ThreadState
    let computer: ComputerModel

    var body: some View {
        if !thread.queue.isEmpty {
            VStack(alignment: .leading, spacing: PoiseSpacing.step) {
                Text(
                    thread.queue.count == 1 ? "Queued: sent when this turn ends" : "Queued: sent in order as turns end"
                )
                .font(PoiseTypography.label)
                .foregroundStyle(Color.poiseMid)
                ForEach(thread.queue) { message in
                    HStack(spacing: PoiseSpacing.step) {
                        Text(message.text.isEmpty ? "A picture" : message.text)
                            .font(PoiseTypography.reading)
                            .foregroundStyle(Color.poiseInk)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button("Send Now") { computer.tell(.send(thread.id, message, now: true)) }
                        Button("Remove") { computer.tell(.unqueue(thread.id, message: message.id)) }
                            .accessibilityLabel("Remove queued message")
                    }
                    .buttonStyle(.understory(.quiet))
                }
            }
            .padding(PoiseSpacing.gutter)
            .background(Color.poiseShade, in: RoundedRectangle(cornerRadius: PoiseRadius.panel))
            .accessibilityElement(children: .contain)
        }
    }
}
