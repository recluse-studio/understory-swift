// Finds the folder where the host keeps threads, worktrees and paired devices.
import Foundation

public struct HostHome: Sendable {
    public let folder: URL

    public init(folder: URL) { self.folder = folder }

    /// `UNDERSTORY_HOME` when set, otherwise `~/.understory`.
    public init(environment: [String: String] = ProcessInfo.processInfo.environment) {
        folder =
            environment["UNDERSTORY_HOME"].map { URL(filePath: $0, directoryHint: .isDirectory) }
            ?? FileManager.default.homeDirectoryForCurrentUser.appending(
                path: ".understory", directoryHint: .isDirectory)
    }

    public var threads: URL { folder.appending(path: "threads", directoryHint: .isDirectory) }
    public var worktrees: URL { folder.appending(path: "worktrees", directoryHint: .isDirectory) }

    /// Pictures sent with messages.
    public var images: URL { folder.appending(path: "images", directoryHint: .isDirectory) }

    /// Makes the folders, readable by their owner only.
    public func prepare() throws {
        for place in [folder, threads, worktrees, images] {
            try FileManager.default.createDirectory(
                at: place, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        }
    }
}
