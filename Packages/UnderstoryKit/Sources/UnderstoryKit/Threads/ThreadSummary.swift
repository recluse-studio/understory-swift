// Carries what the sidebar shows about a thread, without its messages.
import Foundation

public struct ThreadSummary: Codable, Sendable, Equatable, Identifiable {
    public let id: ThreadID
    public let title: String
    public let project: String
    public let branch: String?
    public let agent: String
    public let status: ThreadStatus
    public let isPinned: Bool
    public let changedAt: Date
    /// What it waits for, oldest first.
    public let requests: [Request]
    /// When it began to wait for a person, so the longest wait comes first.
    public let waitingSince: Date?

    public struct Request: Codable, Sendable, Equatable {
        /// Its place in the thread, which no other request there ever has.
        public let id: Int
        public let text: String
    }

    public init(_ state: ThreadState) {
        id = state.id
        title = state.title
        project = state.project
        branch = state.branch
        agent = state.choice.agent
        status = state.status
        isPinned = state.isPinned
        changedAt = state.changedAt
        requests = state.items.compactMap { item in
            if case .request(let request, nil) = item.content { Request(id: item.id, text: request.text) } else { nil }
        }
        waitingSince = state.items.first { if case .request(_, nil) = $0.content { true } else { false } }?.time
    }
}
