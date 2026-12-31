// Lets only one host run for a home folder, and leaves word of where it is.
import Foundation
import UnderstoryKit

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
            let data = try? Data(contentsOf: HostAddress.file(in: home.folder))
            let other = data.flatMap { try? JSONDecoder().decode(HostAddress.self, from: $0) }
            throw HostProblem.alreadyRunning(process: other?.process ?? 0, port: other?.port ?? 0)
        }
    }

    func publish(_ address: HostAddress) throws {
        try PrivateFile.write(JSONEncoder().encode(address), to: HostAddress.file(in: home.folder))
    }

    func release() {
        try? FileManager.default.removeItem(at: HostAddress.file(in: home.folder))
        flock(file, LOCK_UN)
        close(file)
    }
}
