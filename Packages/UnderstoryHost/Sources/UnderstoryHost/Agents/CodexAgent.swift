// Runs Codex as one of the host's agents.
import Foundation
import UnderstoryKit

public struct CodexAgent: CodingAgent {
    public let id = "codex"
    public let name = CodexEvents.agentName
    /// Codex writes its questions as part of the reply and carries on, so it never waits for one.
    public let abilities = AgentAbilities(steers: true, asksQuestions: false)
    private let environment: AgentEnvironment
    private let program: String

    public init(environment: AgentEnvironment, program: String = "codex") {
        self.environment = environment
        self.program = program
    }

    public func begin(_ start: AgentStart) async throws -> any AgentSession {
        guard let path = environment.find(program) else {
            throw AgentProblem.notInstalled(agent: name, command: "npm install -g @openai/codex")
        }
        let process = try ChildProcess(
            path, ["app-server"], folder: start.folder, environment: environment.variables)
        let session = CodexSession(JSONRPCChannel(process, sendsVersion: false), choice: start.choice)
        do { try await session.open(start) } catch {
            await session.end()
            throw error
        }
        return session
    }
}
