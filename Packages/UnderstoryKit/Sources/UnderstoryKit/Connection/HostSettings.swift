// Holds the choices that belong to a host, with the defaults Reset returns to.
import Foundation

public struct HostSettings: Codable, Sendable, Equatable {
    public var newThread = AgentChoice(agent: "claude")
    public var usesWorktree = true
    public var allowsOtherDevices = false
    public var keepsAwake = true
    /// Hours a finished thread stays in the list. Nil keeps it until a person settles it.
    public var settleAfterHours: Int? = 24

    public init() {}
}
