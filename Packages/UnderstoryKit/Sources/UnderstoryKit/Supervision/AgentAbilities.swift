// Says what an agent can really do, so nothing is offered that it would ignore.

public struct AgentAbilities: Codable, Sendable, Equatable {
    /// Takes a message while it works, without stopping first.
    public var steers: Bool
    /// Stops and waits for an answer when it has a question.
    public var asksQuestions: Bool
    public var takesImages: Bool
    /// Only choices the agent itself enforces.
    public var permissions: [PermissionChoice]

    public init(
        steers: Bool, asksQuestions: Bool, takesImages: Bool = true,
        permissions: [PermissionChoice] = PermissionChoice.allCases
    ) {
        self.steers = steers
        self.asksQuestions = asksQuestions
        self.takesImages = takesImages
        self.permissions = permissions
    }
}
