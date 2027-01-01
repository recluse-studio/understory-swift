// Shows one entry of a thread in the form that suits it.
import PoiseKit
import SwiftUI
import UnderstoryKit

struct ThreadItemView: View {
    let item: ThreadItem
    let ref: ThreadRef
    let computer: ComputerModel
    let currentRequest: String?
    /// Where the thread works, for a command that does not say.
    let folder: String
    @Environment(\.foundWords) private var foundWords

    var body: some View {
        switch item.content {
        case .message(let message): sent(message)
        case .reply(let text): ReplyText(text)
        case .activity(let activity): ActivityLine(activity: activity)
        case .request(let request, nil): open(request)
        case .request(let request, let answer?): line(Self.words(for: request, answer))
        case .ending(.failed(let reason)): stopped(reason)
        case .ending(let ending): if ending == .stopped { line("You stopped this turn. Send a message to carry on.") }
        case .undone: line("The last turn's file changes were undone.")
        }
    }

    private func sent(_ message: ThreadMessage) -> some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.step * 2) {
            if !message.images.isEmpty {
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(message.images, id: \.self) {
                            HostImage(name: $0, computer: computer, all: message.images)
                        }
                    }
                }
            }
            if !message.text.isEmpty {
                Text(AttributedString(message.text).marking(foundWords))
                    .font(PoiseTypography.reading)
                    .foregroundStyle(Color.poiseBone)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(PoiseSpacing.gutter)
        .background(Color.poiseLift, in: RoundedRectangle(cornerRadius: PoiseRadius.panel))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.leading, PoiseSpacing.wideGutter * 2)
        .accessibilityElement(children: message.images.isEmpty ? .combine : .contain)
        .accessibilityLabel("You: \(message.text)")
    }

    @ViewBuilder
    private func open(_ request: PendingRequest) -> some View {
        let answer: (RequestAnswer) -> Void = { computer.tell(.answer(ref.thread, request: request.id, $0)) }
        let isCurrent = request.id == currentRequest
        if request.subject == .question {
            QuestionCard(request: request, isCurrent: isCurrent, answer: answer)
        } else {
            RequestCard(request: request, folder: folder, isCurrent: isCurrent, answer: answer)
        }
    }

    private func stopped(_ reason: String) -> some View {
        VStack(alignment: .leading, spacing: PoiseSpacing.step) {
            Text("Stopped").font(PoiseTypography.sectionTitle).accessibilityAddTraits(.isHeader)
            Text(reason).font(PoiseTypography.reading).textSelection(.enabled).fixedSize(
                horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.poiseBone)
        .padding(PoiseSpacing.gutter)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay { RoundedRectangle(cornerRadius: PoiseRadius.panel).strokeBorder(Color.poiseDim) }
    }

    private func line(_ text: String) -> some View {
        Text(AttributedString(text).marking(foundWords)).font(PoiseTypography.control).foregroundStyle(Color.poiseMid)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
    }

    static func words(for request: PendingRequest, _ answer: RequestAnswer) -> String {
        let choice = request.choices.first { $0.id == answer.choice }
        guard let words = choice?.title ?? answer.text else { return "Not answered: \(request.text)" }
        if request.subject == .question { return "\(request.text) — \(words)" }
        if request.subject == .plan { return "Plan: \(words)" }
        return "\(choice?.allows == false ? "Declined" : choice == nil ? words : "Allowed"): \(request.text)"
    }

    /// Everything a person could be looking for in this entry.
    static func searchText(_ item: ThreadItem) -> String {
        switch item.content {
        case .message(let message): message.text
        case .reply(let text): text
        case .activity(let activity): activity.title + "\n" + activity.detail
        case .request(let request, let answer): answer.map { words(for: request, $0) } ?? request.text
        case .ending(.failed(let reason)): reason
        case .ending, .undone: ""
        }
    }
}
