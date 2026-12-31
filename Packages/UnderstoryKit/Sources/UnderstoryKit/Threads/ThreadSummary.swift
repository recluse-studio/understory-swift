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
    /// When it began to wait for a person, so the longest wait comes first.
    public let waitingSince: Date?

    public init(_ state: ThreadState) {
        id = state.id
        title = state.title
        project = state.project
        branch = state.branch
        agent = state.choice.agent
        status = state.status
        isPinned = state.isPinned
        changedAt = state.changedAt
        waitingSince = state.items.first { if case .request(_, nil) = $0.content { true } else { false } }?.time
    }
}
