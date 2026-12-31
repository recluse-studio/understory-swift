// Keeps the devices allowed to use this host. Tokens are stored only as hashes.
import Crypto
import Foundation
import UnderstoryKit

public actor PairedDevices {
    private struct Entry: Codable {
        let device: PairedDevice
        let tokenHash: Data
    }

    private let file: URL
    private var entries: [Entry]
    /// Lets the Mac app and the command on this computer connect without pairing.
    private let localToken: String

    public init(folder: URL) throws {
        file = folder.appending(path: "devices.json")
        let exists = FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
        entries = exists ? try JSONDecoder.history.decode([Entry].self, from: Data(contentsOf: file)) : []
        localToken = Self.makeToken()
        try PrivateFile.write(Data(localToken.utf8), to: Self.localTokenFile(in: folder))
    }

    public static func localTokenFile(in folder: URL) -> URL { folder.appending(path: "local-token") }

    public var devices: [PairedDevice] { entries.map(\.device) }

    /// Returns the token once. It cannot be read again.
    func add(name: String) throws -> (device: PairedDevice, token: String) {
        let token = Self.makeToken()
        let device = PairedDevice(id: UUID(), name: String(name.prefix(80)), pairedAt: Date())
        try save(entries + [Entry(device: device, tokenHash: Self.hash(token))])
        return (device, token)
    }

    enum Holder: Equatable {
        case thisComputer
        case device(UUID)
    }

    func holder(of token: String) -> Holder? {
        let hash = Self.hash(token)
        if Self.matches(hash, Self.hash(localToken)) { return .thisComputer }
        return entries.first { Self.matches(hash, $0.tokenHash) }.map { .device($0.device.id) }
    }

    func revoke(_ id: UUID) throws { try save(entries.filter { $0.device.id != id }) }

    private func save(_ changed: [Entry]) throws {
        try PrivateFile.write(JSONEncoder.history.encode(changed), to: file)
        entries = changed
    }

    private static func makeToken() -> String {
        SymmetricKey(size: .bits256).withUnsafeBytes { Data($0).base64EncodedString() }
    }

    private static func hash(_ token: String) -> Data { Data(SHA256.hash(data: Data(token.utf8))) }

    /// Takes the same time wherever the first difference is.
    static func matches(_ left: Data, _ right: Data) -> Bool {
        left.count == right.count && zip(left, right).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }
}
