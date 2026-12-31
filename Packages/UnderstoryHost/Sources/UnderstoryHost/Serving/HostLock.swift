// Lets only one host run for a home folder, and tells others how to reach it.
import Foundation
import UnderstoryKit

/// What a running host leaves for programs on the same computer.
public struct HostAddress: Codable, Sendable, Equatable {
    public let name: String
    public let process: Int32
    public let port: Int
    public let certificateMark: Data

    static func file(in home: HostHome) -> URL { home.folder.appending(path: "host.json") }

    /// Reads how to connect to this home's host from this computer.
    public static func local(_ home: HostHome) throws -> PairedComputer {
        guard let data = try? Data(contentsOf: file(in: home)),
            let address = try? JSONDecoder().decode(HostAddress.self, from: data),
            let token = try? String(contentsOf: PairedDevices.localTokenFile(in: home.folder), encoding: .utf8)
        else { throw HostProblem.notRunning }
        return PairedComputer(
            name: address.name, addresses: ["127.0.0.1"], port: UInt16(clamping: address.port),
            certificateMark: address.certificateMark, credential: .token(token))
    }
}

public enum HostProblem: Error, Equatable, CustomStringConvertible {
    case alreadyRunning(process: Int32, port: Int)
    case notRunning
    case portInUse(Int)

    public var description: String {
        switch self {
        case .alreadyRunning(let process, let port):
            "Understory is already running on this computer as process \(process), on port \(port)."
        case .notRunning: "Understory is not running on this computer. Start it with: understory serve"
        case .portInUse(let port):
            "Another program is using port \(port). Choose another with: understory serve --port \(port + 1)"
        }
    }
}

final class HostLock: Sendable {
    private let file: Int32
    private let home: HostHome

    init(_ home: HostHome) throws {
        self.home = home
        let path = home.folder.appending(path: "host.lock").path(percentEncoded: false)
        file = open(path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard file >= 0 else { throw POSIXError(.EACCES) }
        // The system frees the lock when the program ends, however it ends.
        guard flock(file, LOCK_EX | LOCK_NB) == 0 else {
            close(file)
            let data = try? Data(contentsOf: HostAddress.file(in: home))
            let other = data.flatMap { try? JSONDecoder().decode(HostAddress.self, from: $0) }
            throw HostProblem.alreadyRunning(process: other?.process ?? 0, port: other?.port ?? 0)
        }
    }

    func publish(_ address: HostAddress) throws {
        try PrivateFile.write(JSONEncoder().encode(address), to: HostAddress.file(in: home))
    }

    func release() {
        try? FileManager.default.removeItem(at: HostAddress.file(in: home))
        flock(file, LOCK_UN)
        close(file)
    }
}
