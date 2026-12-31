// Gives a thread its own copy of a project on its own branch, so threads never disturb each other.
import Foundation
import UnderstoryKit

struct Worktree: Sendable, Equatable {
    /// Where the thread works. The same place inside the project that the person chose.
    let folder: String
    let branch: String

    static func create(
        for thread: ThreadID, titled title: String, project: String, under worktrees: URL,
        _ environment: AgentEnvironment
    ) async throws -> Worktree {
        let git = GitCommand(folder: project, environment: environment)
        guard (try? await git("rev-parse", "--verify", "HEAD")) != nil else { throw WorkspaceProblem.noCommits }
        let inside = try await git("rev-parse", "--show-prefix")
        let name = "\(slug(title))-\(thread.description.prefix(6).lowercased())"
        let place = worktrees.appending(path: "\(slug(URL(filePath: project).lastPathComponent))/\(name)")
        try FileManager.default.createDirectory(
            at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
        let path = place.path(percentEncoded: false)
        _ = try await git("worktree", "add", "--quiet", "-b", "understory/\(name)", path, "HEAD")
        let folder = inside.isEmpty ? path : place.appending(path: inside).path(percentEncoded: false)
        return Worktree(folder: folder, branch: "understory/\(name)")
    }

    /// Removes the folder only when nothing in it is uncommitted. The branch and its commits stay.
    static func remove(_ folder: String, _ environment: AgentEnvironment) async throws {
        let git = GitCommand(folder: folder, environment: environment)
        guard try await git("status", "--porcelain").isEmpty else { throw WorkspaceProblem.unsaved }
        let top = try await git("rev-parse", "--show-toplevel")
        let shared = try await git("rev-parse", "--path-format=absolute", "--git-common-dir")
        _ = try await GitCommand(folder: shared, environment: environment)("worktree", "remove", top)
    }

    /// Lowercase words joined by hyphens, short enough for a folder name.
    static func slug(_ text: String) -> String {
        let words = text.lowercased().split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        let short = words.prefix(6).joined(separator: "-").prefix(40)
        return short.isEmpty ? "thread" : short.trimmingCharacters(in: ["-"])
    }
}
