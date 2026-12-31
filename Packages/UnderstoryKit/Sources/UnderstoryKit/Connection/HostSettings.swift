// Holds the choices that belong to a host, with the defaults Reset returns to.
import Foundation

public struct HostSettings: Codable, Sendable, Equatable {
    public var newThread = AgentChoice(agent: "claude")
    public var usesWorktree = true
    /// On for a Mac, where a person is there to allow each one. A Linux computer may be a server, so it starts off.
    public var allowsOtherDevices = isMac
    public var keepsAwake = true
    /// Hours a finished thread stays in the list. Nil keeps it until a person settles it.
    public var settleAfterHours: Int? = 24

    public init() {}

    #if os(macOS)
        private static let isMac = true
    #else
        private static let isMac = false
    #endif
}
