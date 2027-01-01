// Asks a person to allow or decline exactly one thing. Return alone never answers it.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct RequestCard: View {
    let request: PendingRequest
    /// The thread's own folder.
    let folder: String
    let isCurrent: Bool
    let answer: (RequestAnswer) -> Void
    @State private var wasAnswered = false

    private var title: String {
        let who = request.asker.map { "\($0) asks" } ?? "The agent asks"
        return switch request.subject {
        case .command: "\(who) to run this command"
        case .edit: "\(who) to edit this file"
        case .plan: "\(who) you to approve its plan"
        case .question: who
        }
    }

    var body: some View {
        PoisePanel(role: .shade, cornerRadius: PoiseRadius.panel, padding: PoiseSpacing.gutter) {
            VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
                Text(title).font(PoiseTypography.sectionTitle).foregroundStyle(Color.poiseBone)
                    .accessibilityAddTraits(.isHeader)
                if request.subject == .plan {
                    ReplyText(request.text)
                } else {
                    Text(request.text)
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(Color.poiseBone)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(PoiseSpacing.gutter)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.poiseGround, in: RoundedRectangle(cornerRadius: PoiseRadius.field))
                }
                if let folder = request.folder ?? (request.subject == .command ? folder : nil) {
                    Text("In \(folder)").font(PoiseTypography.label).foregroundStyle(Color.poiseMid).textSelection(
                        .enabled)
                }
                HStack(spacing: PoiseSpacing.gutter) {
                    ForEach(Array(request.choices.enumerated()), id: \.offset) { number, choice in
                        Button(choice.title) {
                            wasAnswered = true
                            answer(RequestAnswer(choice: choice.id))
                        }
                        .buttonStyle(.understory(choice.allows ? .primary : .secondary))
                        .choiceShortcut(number, isOn: isCurrent)
                    }
                }
                .disabled(wasAnswered)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }
}

extension View {
    /// Command and a number answer the oldest open request.
    @ViewBuilder
    func choiceShortcut(_ number: Int, isOn: Bool) -> some View {
        if isOn, number < 9 {
            keyboardShortcut(KeyEquivalent(Character("\(number + 1)"))).help("⌘\(number + 1)")
        } else {
            self
        }
    }
}
