// Finds the host running on this computer and how to reach it.
import Foundation

/// What a running host leaves for programs on the same computer.
public struct HostAddress: Codable, Sendable, Equatable {
    public let name: String
    public let process: Int32
    public let port: Int
    public let certificateMark: Data

    public init(name: String, process: Int32, port: Int, certificateMark: Data) {
        self.name = name
        self.process = process
        self.port = port
        self.certificateMark = certificateMark
    }

    /// `UNDERSTORY_HOME`, or a hidden folder in the person's own.
    public static var folder: URL {
        ProcessInfo.processInfo.environment["UNDERSTORY_HOME"].map { URL(filePath: $0, directoryHint: .isDirectory) }
            ?? URL.homeDirectory.appending(path: ".understory", directoryHint: .isDirectory)
    }

    public static func file(in folder: URL) -> URL { folder.appending(path: "host.json") }

    /// Lets programs on this computer connect without pairing. It changes each time the host starts.
    public static func tokenFile(in folder: URL) -> URL { folder.appending(path: "local-token") }

    /// Nil when no host has run here, or it stopped.
    public static func local(in folder: URL = folder) -> PairedComputer? {
        guard let data = try? Data(contentsOf: file(in: folder)),
            let address = try? JSONDecoder().decode(HostAddress.self, from: data),
            let token = try? String(contentsOf: tokenFile(in: folder), encoding: .utf8)
        else { return nil }
        return PairedComputer(
            id: thisComputer, name: address.name, addresses: ["127.0.0.1"], port: UInt16(clamping: address.port),
            certificateMark: address.certificateMark, credential: .token(token))
    }

    /// The same every time, so drafts and windows find their threads again.
    public static let thisComputer = UUID(uuid: (0, 0, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, 1))
}
