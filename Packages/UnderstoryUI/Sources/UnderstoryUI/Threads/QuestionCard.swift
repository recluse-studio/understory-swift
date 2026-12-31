// Shows an agent's question with every answer it offers, and a field for other words if it takes them.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct QuestionCard: View {
    let request: PendingRequest
    let isCurrent: Bool
    let answer: (RequestAnswer) -> Void
    @State private var words = ""
    @State private var wasAnswered = false

    var body: some View {
        PoisePanel(role: .shade, cornerRadius: PoiseRadius.panel, padding: PoiseSpacing.gutter) {
            VStack(alignment: .leading, spacing: PoiseSpacing.gutter) {
                if let asker = request.asker {
                    Text("\(asker) asks").font(PoiseTypography.label).foregroundStyle(Color.poiseMid)
                }
                Text(request.text)
                    .font(PoiseTypography.sectionTitle)
                    .foregroundStyle(Color.poiseBone)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                VStack(spacing: PoiseSpacing.step * 2) {
                    ForEach(Array(request.choices.enumerated()), id: \.offset) { number, choice in
                        Button(choice.title) { reply(RequestAnswer(choice: choice.id)) }
                            .buttonStyle(ChoiceButtonStyle())
                            .choiceShortcut(number, isOn: isCurrent)
                    }
                }
                if request.acceptsText {
                    HStack(alignment: .bottom, spacing: PoiseSpacing.gutter) {
                        PoiseField("Or answer in your own words", text: $words, placeholder: "Your answer")
                        Button("Send Answer") { reply(RequestAnswer(text: words)) }
                            .buttonStyle(.understory())
                            .disabled(words.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .disabled(wasAnswered)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .contain)
    }

    private func reply(_ choice: RequestAnswer) {
        wasAnswered = true
        answer(choice)
    }
}

private struct ChoiceButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PoiseTypography.reading)
            .foregroundStyle(Color.poiseBone)
            .multilineTextAlignment(.leading)
            .padding(.horizontal, PoiseSpacing.gutter)
            .padding(.vertical, PoiseSpacing.step * 2)
            .frame(maxWidth: .infinity, minHeight: ThisDevice.target, alignment: .leading)
            .background(
                configuration.isPressed ? Color.poiseRise : Color.poiseOverlay,
                in: RoundedRectangle(cornerRadius: PoiseRadius.field)
            )
            .contentShape(Rectangle())
    }
}
