// Describes a computer found on the network before this device has connected to it.
import Foundation

public struct FoundHost: Sendable, Equatable, Identifiable {
    public static let kind = "_understory._tcp"
    public static let usualPort: UInt16 = 47_519

    /// The host's own ID, or its address when a person typed it.
    public let id: String
    public let name: String
    public let addresses: [String]
    public let port: UInt16

    public init(id: String, name: String, addresses: [String], port: UInt16) {
        self.id = id
        self.name = name
        self.addresses = addresses
        self.port = port
    }

    /// An address such as `100.64.0.7`, `studio-mac` or `studio-mac:47519`.
    public init?(typed text: String) {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
        guard 1...2 ~= parts.count, let place = parts.first, !place.isEmpty, !place.contains(where: \.isWhitespace),
            let port = parts.count == 2 ? UInt16(parts[1]) : Self.usualPort, port > 0
        else { return nil }
        self.init(id: text, name: String(place), addresses: [String(place)], port: port)
    }

    /// Reads what a host announced. Nil when it is not one this app can use.
    public init?(name: String, facts: [String: String]) {
        guard let id = facts["id"], let port = facts["port"].flatMap(UInt16.init),
            let addresses = facts["at"]?.split(separator: ",").map(String.init), !addresses.isEmpty
        else { return nil }
        self.init(id: id, name: name, addresses: addresses, port: port)
    }

    /// What a host announces: where it is, and nothing about its threads.
    public static func facts(_ identity: HostIdentity, port: Int, addresses: [String]) -> [(String, String)] {
        [("id", identity.id.uuidString), ("port", String(port)), ("at", addresses.prefix(4).joined(separator: ","))]
    }
}
