// Asks an agent's questions one at a time and gathers the answers it is waiting for.
import UnderstoryKit

struct QuestionRound: Sendable, Equatable {
    struct Question: Sendable, Equatable {
        /// What the agent calls it.
        let key: String
        let text: String
        /// Each choice's ID is the value the agent expects back.
        let choices: [PendingRequest.Choice]
        var acceptsText = true
    }

    enum Answer: Sendable, Equatable {
        case choice(String)
        case text(String)

        var value: String {
            switch self {
            case .choice(let value), .text(let value): value
            }
        }
    }

    let id: String
    let questions: [Question]
    var asker: String?
    private(set) var answers: [String: Answer] = [:]

    init(id: String, questions: [Question], asker: String? = nil) {
        self.id = id
        self.questions = questions
        self.asker = asker
    }

    /// The next question to show, or nil when all are answered.
    var current: PendingRequest? {
        guard answers.count < questions.count else { return nil }
        let question = questions[answers.count]
        return PendingRequest(
            id: "\(id)#\(answers.count)", subject: .question, text: question.text, choices: question.choices,
            acceptsText: question.acceptsText || question.choices.isEmpty, asker: asker)
    }

    mutating func take(_ answer: RequestAnswer) {
        guard answers.count < questions.count else { return }
        answers[questions[answers.count].key] = answer.choice.map { .choice($0) } ?? .text(answer.text ?? "")
    }
}
