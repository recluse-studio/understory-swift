// Lists everything a device can say to a host.
import Foundation

public enum DeviceMessage: Codable, Sendable, Equatable {
    /// Always first. Nothing else is read until the host welcomes the device.
    case hello(protocolVersion: Int, Credential)
    case follow(ThreadID, after: Int)
    case unfollow(ThreadID)
    case request(Int, HostRequest)

    /// Raised when a device and a host could no longer understand each other.
    public static let protocolVersion = 1
}

public enum Credential: Codable, Sendable, Equatable {
    /// A new device, which waits to be let in.
    case asking(deviceName: String)
    case token(String)
}

/// Something a device asks the host to do or find out.
public enum HostRequest: Codable, Sendable, Equatable {
    case start(NewThread)
    case send(ThreadID, ThreadMessage, now: Bool)
    case unqueue(ThreadID, message: UUID)
    case answer(ThreadID, request: String, RequestAnswer)
    case stop(ThreadID)
    case choose(ThreadID, AgentChoice)
    case settle(ThreadID, Bool)
    case pin(ThreadID, Bool)
    case rename(ThreadID, String)
    case delete(ThreadID)
    case undoTurn(ThreadID)
    case readChanges(ThreadID, ChangeRange)
    case readLines(ThreadID, ChangeRange, path: String, ignoringSpace: Bool)
    case readFile(ThreadID, path: String)
    case findFiles(ThreadID, letters: String)
    /// The agent's own commands, once it has said what they are.
    case readCommands(ThreadID)
    /// Saves a picture on the host and replies with the name a message uses for it.
    case addImage(Data, ending: String)
    case readImage(String)
    case readAgents
    case addProject(folder: String)
    case removeProject(Project.ID)
    case readSettings
    case saveSettings(HostSettings)
    case readDevices
    case revoke(device: UUID)
    /// Lets in a device that is waiting, or declines it. Only this computer may.
    case allow(UUID, Bool)
}

/// What a person chose before sending a thread's first message.
public struct NewThread: Codable, Sendable, Equatable {
    public let project: Project.ID
    public let message: ThreadMessage
    public let choice: AgentChoice
    public let usesWorktree: Bool

    public init(project: Project.ID, message: ThreadMessage, choice: AgentChoice, usesWorktree: Bool) {
        self.project = project
        self.message = message
        self.choice = choice
        self.usesWorktree = usesWorktree
    }
}
