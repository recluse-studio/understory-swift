// Packs a host's addresses, certificate mark and one-time secret into text a person can scan or type.
import Foundation

public struct PairingCode: Sendable, Equatable {
    /// IPv4 addresses, best first. A Tailscale address works away from home.
    public let addresses: [String]
    public let port: UInt16
    /// The first 16 bytes of the certificate's SHA-256.
    public let certificateMark: Data
    public let secret: Data

    public static let markLength = 16
    public static let secretLength = 10
    private static let maxAddresses = 3
    private static let letters = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ".utf8)

    public init(addresses: [String], port: UInt16, certificateMark: Data, secret: Data) {
        self.addresses = Array(addresses.prefix(Self.maxAddresses))
        self.port = port
        self.certificateMark = certificateMark
        self.secret = secret
    }

    /// Groups of four letters. I, L, O and U are never used.
    public var text: String {
        var bytes: [UInt8] = [UInt8(addresses.count)]
        for address in addresses { bytes += address.split(separator: ".").compactMap { UInt8($0) } }
        bytes += [UInt8(port >> 8), UInt8(port & 0xff)] + certificateMark + secret
        let letters = Self.encode(bytes)
        return stride(from: 0, to: letters.count, by: 4)
            .map { String(decoding: letters[$0..<min($0 + 4, letters.count)], as: UTF8.self) }
            .joined(separator: "-")
    }

    public init?(text: String) {
        guard let bytes = Self.decode(text), let count = bytes.first.map(Int.init), 1...Self.maxAddresses ~= count
        else { return nil }
        let portStart = 1 + count * 4
        guard bytes.count == portStart + 2 + Self.markLength + Self.secretLength else { return nil }
        addresses = (0..<count).map { bytes[(1 + $0 * 4)..<(5 + $0 * 4)].map(String.init).joined(separator: ".") }
        port = UInt16(bytes[portStart]) << 8 | UInt16(bytes[portStart + 1])
        certificateMark = Data(bytes[(portStart + 2)...].prefix(Self.markLength))
        secret = Data(bytes.suffix(Self.secretLength))
    }

    private static func encode(_ bytes: [UInt8]) -> [UInt8] {
        var letters: [UInt8] = []
        var bits = 0
        var held: UInt32 = 0
        for byte in bytes {
            held = held << 8 | UInt32(byte)
            bits += 8
            while bits >= 5 {
                bits -= 5
                letters.append(Self.letters[Int(held >> UInt32(bits) & 31)])
            }
        }
        if bits > 0 { letters.append(Self.letters[Int(held << UInt32(5 - bits) & 31)]) }
        return letters
    }

    private static func decode(_ text: String) -> [UInt8]? {
        var bytes: [UInt8] = []
        var bits = 0
        var held: UInt32 = 0
        for letter in text.uppercased().utf8 where letter != UInt8(ascii: "-") && letter != UInt8(ascii: " ") {
            let clear = [UInt8(ascii: "O"): UInt8(ascii: "0"), UInt8(ascii: "I"): 49, UInt8(ascii: "L"): 49][letter]
            guard let value = letters.firstIndex(of: clear ?? letter) else { return nil }
            held = held << 5 | UInt32(value)
            bits += 5
            if bits >= 8 {
                bits -= 8
                bytes.append(UInt8(held >> UInt32(bits) & 255))
            }
        }
        return bytes
    }
}
