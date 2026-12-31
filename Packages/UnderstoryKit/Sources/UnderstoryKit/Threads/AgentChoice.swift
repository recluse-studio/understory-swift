// Names the agent, model, effort and permission a thread runs with.

public struct AgentChoice: Codable, Sendable, Equatable {
    public var agent: String
    public var model: String?
    public var effort: String?
    public var permission: PermissionChoice

    public init(agent: String, model: String? = nil, effort: String? = nil, permission: PermissionChoice = .ask) {
        self.agent = agent
        self.model = model
        self.effort = effort
        self.permission = permission
    }
}
