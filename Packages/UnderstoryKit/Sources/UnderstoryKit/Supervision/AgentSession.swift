// Describes one running conversation with an agent.
import Foundation

public protocol AgentSession: Sendable {
    /// Finishes when the agent's program ends.
    var events: AsyncStream<AgentEvent> { get }
    /// Starts a turn, or steers the current one if the agent can.
    func send(_ prompt: AgentPrompt) async throws
    func answer(_ request: String, with answer: RequestAnswer) async throws
    func setPermission(_ permission: PermissionChoice) async throws
    /// Stops the turn and keeps the conversation.
    func interrupt() async
    /// Ends the program and everything it started.
    func end() async
}

public struct AgentPrompt: Sendable, Equatable {
    public let text: String
    public let images: [URL]

    public init(text: String, images: [URL] = []) {
        self.text = text
        self.images = images
    }
}
