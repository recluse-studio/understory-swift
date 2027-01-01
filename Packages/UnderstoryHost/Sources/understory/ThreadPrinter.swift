// Prints threads as plain text that fits a terminal and needs no colour, or as JSON for other programs.
import Foundation
import UnderstoryKit

enum ThreadPrinter {
    static func json(_ value: some Encodable) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .iso8601
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    static func shortID(_ id: ThreadID) -> String { String(id.description.prefix(8)).lowercased() }

    /// Waiting first, then the rest by when they last changed.
    static func list(_ threads: [ThreadSummary], projects: [Project]) -> String {
        guard !threads.isEmpty else {
            return "No threads yet. Start one with: understory start --project <folder> \"What to do\""
        }
        let names = Dictionary(projects.map { ($0.id, $0.name) }, uniquingKeysWith: { $1 })
        let sorted = threads.sorted {
            $0.status == $1.status ? $0.changedAt > $1.changedAt : $0.status < $1.status
        }
        let rows = sorted.map { thread in
            [
                thread.status.word, shortID(thread.id), cut(thread.title, 44),
                cut(names[thread.project] ?? URL(filePath: thread.project).lastPathComponent, 14),
                thread.changedAt.formatted(date: .omitted, time: .shortened),
            ]
        }
        return table([["STATUS", "ID", "THREAD", "PROJECT", "CHANGED"]] + rows)
    }

    static func thread(_ state: ThreadState) -> String {
        var parts = ["\(state.title)\n\(state.status.word) · \(state.choice.agent) · \(state.folder)"]
        parts += state.shownItems.map(item)
        if !state.queue.isEmpty {
            parts.append("Waiting to be sent:\n" + state.queue.map { indent($0.text) }.joined(separator: "\n"))
        }
        if let request = state.requests.first { parts.append(answers(request, shortID(state.id))) }
        return parts.joined(separator: "\n\n")
    }

    private static func item(_ item: ThreadItem) -> String {
        switch item.content {
        case .message(let message): return "You:\n" + indent(message.text)
        case .reply(let text): return text.trimmingCharacters(in: .whitespacesAndNewlines)
        case .activity(let step):
            let detail = step.isFailure && !step.detail.isEmpty ? "\n" + indent(step.detail) : ""
            return (step.isFailure ? "Failed: " : "- ") + step.title + detail
        case .request(let request, let answer):
            let words = answer.map { answer in
                let title = request.choices.first { $0.id == answer.choice }?.title
                return "\nAnswer: \(title ?? answer.text ?? "none was needed")"
            }
            return ask(request) + "\n" + indent(request.text) + (words ?? "")
        case .ending(.stopped): return "You stopped this turn. Send a message to carry on."
        case .ending(.failed(let reason)): return "Stopped: \(reason)"
        case .ending(.finished): return ""
        case .undone(let turn): return "Turn \(turn) was undone."
        }
    }

    private static func ask(_ request: PendingRequest) -> String {
        let who = request.asker.map { "\($0) asks" } ?? "The agent asks"
        let place = request.folder.map { " in \($0)" } ?? ""
        return switch request.subject {
        case .command: "\(who) to run this\(place):"
        case .edit: "\(who) to edit\(place):"
        case .plan: "\(who) you to approve a plan:"
        case .question: "\(who):"
        }
    }

    /// The exact commands that answer a request.
    private static func answers(_ request: PendingRequest, _ id: String) -> String {
        let choices = request.choices.enumerated().map { number, choice in
            let word = choice.id.contains(" ") || request.subject == .question ? "\(number + 1)" : choice.id
            return "  understory answer \(id) \(word)" + (word == "\(number + 1)" ? "   # \(choice.title)" : "")
        }
        let typed = request.acceptsText ? ["  understory answer \(id) --text \"Your own words\""] : []
        return (["Answer with:"] + choices + typed).joined(separator: "\n")
    }

    static func table(_ rows: [[String]]) -> String {
        let widths = (rows.first ?? []).indices.map { column in rows.map { $0[column].count }.max() ?? 0 }
        return rows.map { row in
            zip(row, widths).map { $0.padding(toLength: $1, withPad: " ", startingAt: 0) }.joined(separator: "  ")
                .trimmingCharacters(in: .whitespaces)
        }.joined(separator: "\n")
    }

    private static func cut(_ text: String, _ limit: Int) -> String {
        text.count > limit ? text.prefix(limit - 1).trimmingCharacters(in: .whitespaces) + "…" : text
    }

    private static func indent(_ text: String) -> String {
        text.split(separator: "\n", omittingEmptySubsequences: false).map { "  \($0)" }.joined(separator: "\n")
    }
}
