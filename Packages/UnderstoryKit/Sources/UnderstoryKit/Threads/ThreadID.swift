// Names one thread, on every device and in its history file.
import Foundation

public struct ThreadID: Hashable, Codable, Sendable, CustomStringConvertible {
    public let value: String

    public init() { value = UUID().uuidString.lowercased() }

    /// Accepts only letters, digits and hyphens, because the name becomes a file name.
    public init?(_ value: String) {
        let allowed = value.utf8.allSatisfy { UInt8(ascii: "a")...UInt8(ascii: "z") ~= $0 || 48...57 ~= $0 || $0 == 45 }
        guard allowed, 1...64 ~= value.utf8.count else { return nil }
        self.value = value
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        guard let id = ThreadID(try container.decode(String.self)) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a thread name")
        }
        self = id
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }

    public var description: String { value }
}
