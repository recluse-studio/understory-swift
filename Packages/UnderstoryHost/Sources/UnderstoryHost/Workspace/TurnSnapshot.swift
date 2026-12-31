// Saves the files of a folder as they are, without touching its index, branches or history.
import Foundation
import UnderstoryKit

struct TurnSnapshot: Sendable {
    let git: GitCommand

    init(folder: String, _ environment: AgentEnvironment) { git = GitCommand(folder: folder, environment: environment) }

    /// Returns git's name for the saved files. Ignored files are left out.
    func save() async throws -> String {
        try await withIndex { index in
            let own = URL(filePath: try await git("rev-parse", "--path-format=absolute", "--git-path", "index"))
            // Starting from the real index means only changed files are read again.
            try? FileManager.default.copyItem(at: own, to: index)
            _ = try await git("add", "--all", "--", ":/", index: index)
            return try await git("write-tree", index: index)
        }
    }

    /// Saves the files and keeps them from being cleaned up, under a name no branch list shows.
    func save(_ thread: ThreadID, turn: Int, _ moment: String) async throws -> String {
        let tree = try await save()
        let who = ["-c", "user.name=Understory", "-c", "user.email=understory@localhost", "-c", "commit.gpgsign=false"]
        let commit = try await git.run(who + ["commit-tree", tree, "-m", "Understory turn \(turn), \(moment)"])
        _ = try await git("update-ref", Self.name(thread, turn, moment), commit)
        return tree
    }

    /// The files before a thread's first turn.
    func beginning(of thread: ThreadID) async throws -> String {
        try await git("rev-parse", "--verify", "\(Self.name(thread, 1, "before"))^{tree}")
    }

    func forget(_ thread: ThreadID) async {
        guard let names = try? await git("for-each-ref", "--format=%(refname)", "refs/understory/\(thread)/") else {
            return
        }
        for name in names.split(separator: "\n") { _ = try? await git("update-ref", "-d", String(name)) }
    }

    func withIndex<Result: Sendable>(_ work: (URL) async throws -> Result) async throws -> Result {
        let index = FileManager.default.temporaryDirectory.appending(path: "understory-index-\(UUID())")
        defer { try? FileManager.default.removeItem(at: index) }
        return try await work(index)
    }

    private static func name(_ thread: ThreadID, _ turn: Int, _ moment: String) -> String {
        "refs/understory/\(thread)/\(turn)-\(moment)"
    }
}
