// Lists everything a host can say to a device.
import Foundation

public enum HostMessage: Codable, Sendable, Equatable {
    case welcome(HostIdentity, token: String?)
    case refused(Refusal)
    /// Sent after the welcome and whenever the list of projects changes.
    case overview([ThreadSummary], [Project])
    case summary(ThreadSummary)
    case removed(ThreadID)
    case events([ThreadEvent])
    case reply(Int, HostReply)
}

public struct HostIdentity: Codable, Sendable, Equatable {
    public let id: UUID
    public let name: String

    public init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }
}

public enum Refusal: String, Codable, Sendable, Equatable, Error {
    case wrongCode, notPaired, updateDevice, updateHost

    public var message: String {
        switch self {
        case .wrongCode: "That pairing code has expired or was already used. Make a new one on the computer."
        case .notPaired: "This device is no longer paired with that computer. Pair it again."
        case .updateDevice: "The computer runs a newer Understory. Update this device."
        case .updateHost: "This device runs a newer Understory. Update the computer."
        }
    }
}

public enum HostReply: Codable, Sendable, Equatable {
    case done
    /// Done, with something the person should know.
    case note(String)
    case started(ThreadID)
    case changes(ChangeList)
    case lines(ChangedLines)
    case file(Data)
    case names([String])
    case agents([AgentReport])
    case settings(HostSettings)
    case devices([PairedDevice])
    case pairingCode(String, expires: Date)
    case failed(String)
}

/// A device that may use this host. Its token never leaves the device.
public struct PairedDevice: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let pairedAt: Date

    public init(id: UUID, name: String, pairedAt: Date) {
        self.id = id
        self.name = name
        self.pairedAt = pairedAt
    }
}
