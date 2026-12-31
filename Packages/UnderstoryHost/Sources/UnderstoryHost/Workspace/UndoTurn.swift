// Puts a turn's files back as they were before it. Commits the agent made are left in the history.
import Foundation

struct UndoTurn: Sendable {
    let folder: String
    let environment: AgentEnvironment

    /// Returns the files it put back. Changes nothing if any of them changed after the turn.
    func undo(before: String, after: String) async throws -> [String] {
        let snapshot = TurnSnapshot(folder: folder, environment)
        let git = snapshot.git
        let turn = try await Self.changes(git, from: after, to: before)
        guard !turn.isEmpty else { return [] }
        let since = Set(try await Self.changes(git, from: after, to: snapshot.save()).map(\.path))
        let conflicts = turn.map(\.path).filter(since.contains)
        guard conflicts.isEmpty else { throw WorkspaceProblem.changedSince(conflicts) }

        let top = URL(filePath: try await git("rev-parse", "--show-toplevel"), directoryHint: .isDirectory)
        // Remove first, so a file can return where a folder stood.
        for change in turn where change.isGone { try remove(change.path, under: top) }
        let returning = turn.filter { !$0.isGone }.map(\.path)
        guard !returning.isEmpty else { return turn.map(\.path) }
        try await snapshot.withIndex { index in
            _ = try await git("read-tree", before, index: index)
            let whole = GitCommand(folder: top.path(percentEncoded: false), environment: environment)
            _ = try await whole(
                "checkout-index", "--force", "-z", "--stdin", index: index, input: returning.map { $0 + "\0" }.joined())
        }
        return turn.map(\.path)
    }

    private static func changes(_ git: GitCommand, from old: String, to new: String) async throws -> [(
        path: String, isGone: Bool
    )] {
        let parts = try await git("diff-tree", "-r", "-z", "--no-renames", "--name-status", old, new).split(
            separator: "\0")
        return stride(from: 0, to: parts.count - 1, by: 2).map { (String(parts[$0 + 1]), parts[$0] == "D") }
    }

    /// Removes a file, then any folders that leaves empty.
    private func remove(_ path: String, under top: URL) throws {
        var place = top.appending(path: path)
        try FileManager.default.removeItem(at: place)
        for _ in path.split(separator: "/").dropLast() {
            place.deleteLastPathComponent()
            guard rmdir(place.path(percentEncoded: false)) == 0 else { return }
        }
    }
}
