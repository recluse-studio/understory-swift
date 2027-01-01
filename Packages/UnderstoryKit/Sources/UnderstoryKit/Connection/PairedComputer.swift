// Remembers a computer this device connects to: where it is, how to know it, and the token it gave.
import Foundation

public struct PairedComputer: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    /// The host's own ID, which it also announces on the network. Nil until it first answers.
    public var hostID: UUID?
    public var name: String
    public var addresses: [String]
    public var port: UInt16
    /// The first 16 bytes of its certificate's SHA-256. Empty until it first answers.
    public var certificateMark: Data
    public var credential: Credential

    public static let markLength = 16

    public init(
        id: UUID = UUID(), name: String, addresses: [String], port: UInt16, certificateMark: Data,
        credential: Credential
    ) {
        self.id = id
        self.name = name
        self.addresses = addresses
        self.port = port
        self.certificateMark = certificateMark
        self.credential = credential
    }

    /// Asks a computer this device has not used before. Its certificate is learned then, and nothing else is trusted after.
    public init(asking host: FoundHost, deviceName: String) {
        self.init(
            name: host.name, addresses: host.addresses, port: host.port, certificateMark: Data(),
            credential: .asking(deviceName: deviceName))
    }

    /// Forgets the computer's certificate and this device's token, to be let in once more.
    mutating func ask(as deviceName: String) {
        certificateMark = Data()
        credential = .asking(deviceName: deviceName)
    }

    /// True only for the first conversation with a new computer.
    public var isAsking: Bool { if case .asking = credential { true } else { false } }
}
