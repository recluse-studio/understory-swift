// Holds one thing an agent asked a person, and the answers it will accept.
import Foundation

public struct PendingRequest: Codable, Sendable, Equatable, Identifiable {
    public enum Subject: String, Codable, Sendable { case command, edit, plan, question }

    public struct Choice: Codable, Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        public let allows: Bool

        public init(id: String, title: String, allows: Bool = true) {
            self.id = id
            self.title = title
            self.allows = allows
        }
    }

    public let id: String
    public let subject: Subject
    /// The exact command, the question, or the plan.
    public let text: String
    public let folder: String?
    public let choices: [Choice]
    public let acceptsText: Bool
    /// The subagent that asked, when it was not the thread's own agent.
    public let asker: String?

    public init(
        id: String, subject: Subject, text: String, folder: String? = nil, choices: [Choice],
        acceptsText: Bool = false, asker: String? = nil
    ) {
        self.id = id
        self.subject = subject
        self.text = text
        self.folder = folder
        self.choices = choices
        self.acceptsText = acceptsText
        self.asker = asker
    }

    public func accepts(_ answer: RequestAnswer) -> Bool {
        answer.choice.map { id in choices.contains { $0.id == id } } ?? (acceptsText && answer.text?.isEmpty == false)
    }
}

public struct RequestAnswer: Codable, Sendable, Equatable {
    public let choice: String?
    public let text: String?

    public init(choice: String? = nil, text: String? = nil) {
        self.choice = choice
        self.text = text
    }
}
