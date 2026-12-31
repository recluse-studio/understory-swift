// Remembers a computer this device is paired with: where it is, how to know it, and the token it gave.
import Foundation

public struct PairedComputer: Codable, Sendable, Equatable, Identifiable {
    public let id: UUID
    public var name: String
    public var addresses: [String]
    public var port: UInt16
    public let certificateMark: Data
    public var credential: Credential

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

    public init(_ code: PairingCode, deviceName: String) {
        self.init(
            name: code.addresses.first ?? "Computer", addresses: code.addresses, port: code.port,
            certificateMark: code.certificateMark,
            credential: .pairing(secret: code.secret, deviceName: deviceName))
    }
}
