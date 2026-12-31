// Runs Claude Code as one of the host's agents.
import Foundation
import UnderstoryKit

public struct ClaudeAgent: CodingAgent {
    public let id = "claude"
    public let name = ClaudeEvents.agentName
    public let abilities = AgentAbilities(steers: true, asksQuestions: true)
    private let environment: AgentEnvironment
    private let program: String

    public init(environment: AgentEnvironment, program: String = "claude") {
        self.environment = environment
        self.program = program
    }

    public func begin(_ start: AgentStart) async throws -> any AgentSession {
        guard let path = environment.find(program) else {
            throw AgentProblem.notInstalled(agent: name, command: "curl -fsSL https://claude.ai/install.sh | bash")
        }
        let process = try ChildProcess(
            path, ClaudeWire.arguments(start), folder: start.folder, environment: environment.variables)
        let session = ClaudeSession(process)
        try await session.open()
        return session
    }
}
