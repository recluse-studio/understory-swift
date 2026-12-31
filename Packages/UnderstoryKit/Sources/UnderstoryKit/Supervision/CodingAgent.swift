// Describes an agent the host can run, whatever program is behind it.

public protocol CodingAgent: Sendable {
    var id: String { get }
    var name: String { get }
    var abilities: AgentAbilities { get }
    /// Starts the agent's program. No turn begins until a prompt is sent.
    func begin(_ start: AgentStart) async throws -> any AgentSession
}

public struct AgentStart: Sendable, Equatable {
    public let folder: String
    public let choice: AgentChoice
    /// The conversation to resume, or nil for a new one.
    public let session: String?

    public init(folder: String, choice: AgentChoice, session: String? = nil) {
        self.folder = folder
        self.choice = choice
        self.session = session
    }
}

/// Why an agent could not go on, in words that say what to do.
public enum AgentProblem: Error, Sendable, Equatable, CustomStringConvertible {
    case notInstalled(agent: String, command: String)
    case signedOut(agent: String, command: String)
    case limitReached(agent: String, resets: String?)
    case ended(agent: String, reason: String)

    public var description: String {
        switch self {
        case .notInstalled(let agent, let command): "\(agent) is not installed on this computer. Run: \(command)"
        case .signedOut(let agent, let command): "\(agent) is signed out on this computer. Run: \(command)"
        case .limitReached(let agent, let resets):
            "\(agent) reached its usage limit." + (resets.map { " It resets \($0)." } ?? "")
        case .ended(let agent, let reason):
            "\(agent) stopped unexpectedly." + (reason.isEmpty ? "" : " It said: \(reason)")
        }
    }
}
