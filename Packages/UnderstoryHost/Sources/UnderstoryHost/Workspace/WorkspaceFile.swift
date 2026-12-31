// Reads a file for a device, only from inside a thread's own folder.
import Foundation

struct WorkspaceFile: Sendable {
    static let maxBytes = 20 * 1024 * 1024
    let folder: String

    func read(_ path: String) throws -> Data {
        let root = URL(filePath: folder, directoryHint: .isDirectory).resolvingSymlinksInPath()
        let place = path.hasPrefix("/") ? URL(filePath: path) : root.appending(path: path)
        // Follow links before checking, so none can lead outside.
        let file = place.standardizedFileURL.resolvingSymlinksInPath()
        guard file.path(percentEncoded: false).hasPrefix(root.path(percentEncoded: false)) else {
            throw WorkspaceProblem.outside(path)
        }
        let size = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size <= Self.maxBytes else { throw WorkspaceProblem.tooLarge(path) }
        return try Data(contentsOf: file)
    }

    /// Files whose path holds these letters in order, best first. Ignored files are left out.
    func find(_ letters: String, _ environment: AgentEnvironment) async throws -> [String] {
        let git = GitCommand(folder: folder, environment: environment)
        let list = try await git("ls-files", "-z", "--cached", "--others", "--exclude-standard").split(separator: "\0")
            .map(String.init)
        let wanted = letters.lowercased()
        let found = list.compactMap { path -> (path: String, score: Int)? in
            let whole = path.lowercased()
            if whole.split(separator: "/").last?.hasPrefix(wanted) == true { return (path, 0) }
            if whole.contains(wanted) { return (path, 1) }
            var rest = wanted[...]
            for letter in whole where letter == rest.first { rest.removeFirst() }
            return rest.isEmpty ? (path, 2) : nil
        }
        return found.sorted { ($0.score, $0.path.count, $0.path) < ($1.score, $1.path.count, $1.path) }.prefix(20).map(
            \.path)
    }
}
