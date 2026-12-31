// Tells a device what an agent offers on this host, or how to get it.

public struct AgentReport: Codable, Sendable, Equatable, Identifiable {
    public struct Model: Codable, Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        public let efforts: [String]

        public init(id: String, title: String, efforts: [String] = []) {
            self.id = id
            self.title = title
            self.efforts = efforts
        }
    }

    public let id: String
    public let name: String
    public let abilities: AgentAbilities
    public var version: String?
    public var models: [Model]
    /// What to run on the host before this agent can be used. Nil when it is ready.
    public var fix: String?

    public init(
        id: String, name: String, abilities: AgentAbilities, version: String? = nil, models: [Model] = [],
        fix: String? = nil
    ) {
        self.id = id
        self.name = name
        self.abilities = abilities
        self.version = version
        self.models = models
        self.fix = fix
    }
}
