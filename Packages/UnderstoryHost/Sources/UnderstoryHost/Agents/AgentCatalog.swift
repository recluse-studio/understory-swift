// Lists the agents the host can run.
import UnderstoryKit

public struct AgentCatalog: Sendable {
    public let agents: [any CodingAgent]

    public init(_ agents: [any CodingAgent]) { self.agents = agents }

    public init(environment: AgentEnvironment) {
        agents = [
            ClaudeAgent(environment: environment), CodexAgent(environment: environment),
            ProtocolAgent.antigravity(environment), ProtocolAgent.openCode(environment),
        ]
    }

    public func agent(_ id: String) -> (any CodingAgent)? { agents.first { $0.id == id } }
}
