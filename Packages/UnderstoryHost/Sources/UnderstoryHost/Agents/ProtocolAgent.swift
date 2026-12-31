// Runs any agent that speaks the Agent Client Protocol. Each one is a short description, not new code.
import Foundation
import UnderstoryKit

public struct ProtocolAgent: CodingAgent {
    struct Description: Sendable {
        let id: String
        let name: String
        let program: String
        let install: String
        let signIn: String
        let permissions: [PermissionChoice]
        /// The mode to choose for a permission, for an agent that has modes.
        var modes: [PermissionChoice: String] = [:]
        /// Settings that enforce a permission, for an agent that reads them when it starts.
        var settings: @Sendable (PermissionChoice) -> [String: String] = { _ in [:] }
        /// The tool whose step is not shown, because the question itself is.
        let questionTool: String
    }

    let description: Description
    private let environment: AgentEnvironment
    private let program: String

    public var id: String { description.id }
    public var name: String { description.name }
    public var abilities: AgentAbilities {
        AgentAbilities(steers: false, asksQuestions: true, permissions: description.permissions)
    }

    public static func antigravity(_ environment: AgentEnvironment, program: String = "agy") -> ProtocolAgent {
        let description = Description(
            id: "antigravity", name: "Antigravity", program: "agy",
            install: "curl -fsSL https://antigravity.google/cli/install.sh | bash", signIn: "agy login",
            permissions: [.ask, .auto], modes: [.ask: "default", .auto: "auto"], questionTool: "ask_question")
        return ProtocolAgent(description: description, environment: environment, program: program)
    }

    public static func openCode(_ environment: AgentEnvironment, program: String = "opencode") -> ProtocolAgent {
        let description = Description(
            id: "opencode", name: "OpenCode", program: "opencode",
            install: "curl -fsSL https://opencode.ai/install | bash", signIn: "opencode auth login",
            permissions: [.ask, .full],
            settings: { permission in
                let rule: JSONValue = permission == .full ? "allow" : "ask"
                let rules: JSONValue = ["bash": rule, "shell": rule, "edit": rule, "webfetch": rule]
                return ["OPENCODE_CONFIG_CONTENT": (["permission": rules] as JSONValue).line]
            }, questionTool: "question")
        return ProtocolAgent(description: description, environment: environment, program: program)
    }

    public func begin(_ start: AgentStart) async throws -> any AgentSession {
        guard let path = environment.find(program) else {
            throw AgentProblem.notInstalled(agent: name, command: description.install)
        }
        let process = try ChildProcess(
            path, ["acp"], folder: start.folder,
            environment: environment.variables.merging(description.settings(start.choice.permission)) { $1 })
        let session = ProtocolSession(JSONRPCChannel(process, sendsVersion: true), description)
        do { try await session.open(start) } catch let failure as JSONRPCChannel.Failure {
            await session.end()
            throw failure.problem(description)
        }
        return session
    }
}

extension JSONRPCChannel.Failure {
    /// The protocol's code for an account that must sign in first.
    private static let signInNeeded = -32000

    func problem(_ agent: ProtocolAgent.Description) -> AgentProblem {
        code == Self.signInNeeded
            ? .signedOut(agent: agent.name, command: agent.signIn) : .ended(agent: agent.name, reason: message)
    }
}
