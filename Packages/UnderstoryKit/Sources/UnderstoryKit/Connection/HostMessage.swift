// Lists everything a host can say to a device.
import Foundation

public enum HostMessage: Codable, Sendable, Equatable {
    /// A new device also gets a token, and every address the host can be reached at.
    case welcome(HostIdentity, token: String?, addresses: [String])
    /// The device must be allowed by a person at the computer first.
    case waiting
    case refused(Refusal)
    /// Sent after the welcome and whenever the list of projects changes.
    case overview([ThreadSummary], [Project])
    case summary(ThreadSummary)
    case removed(ThreadID)
    case events([ThreadEvent])
    case reply(Int, HostReply)
    /// Devices waiting to be allowed. Only programs on the computer itself are told.
    case asking([AskingDevice])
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
    case notAllowed, notPaired, updateDevice, updateHost
    /// Found by the device itself: the computer shows a certificate other than the one it knows.
    case replaced

    /// Whether the computer has to let this device in once more, as if it were new.
    public var needsNewPairing: Bool { self == .notPaired || self == .replaced }

    public var message: String {
        switch self {
        case .notAllowed: "It was not allowed on the computer. Try again, then press Allow there."
        case .notPaired: "This device was removed from that computer. Connect it again."
        case .replaced: "Its identity changed, as it does when Understory is installed there again."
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
    case failed(String)
}

/// A device that wants to use this host and has not been let in.
public struct AskingDevice: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let address: String

    public init(id: UUID = UUID(), name: String, address: String) {
        self.id = id
        self.name = name
        self.address = address
    }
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
