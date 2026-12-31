// Gives threads real folders: worktrees, snapshots, changes and files, or plain folders without git.
import Foundation
import UnderstoryKit

public struct GitWorkspace: ThreadWorkspace {
    private static let noGitNote = "This folder has no git, so there are no changes to show and turns cannot be undone."
    private let home: HostHome
    private let environment: AgentEnvironment

    public init(home: HostHome, environment: AgentEnvironment) {
        self.home = home
        self.environment = environment
    }

    public func open(_ project: Project.ID, for thread: ThreadID, titled title: String, usesWorktree: Bool) async throws
        -> ThreadPlace
    {
        guard usesWorktree, await git(project).isRepository else {
            let branch = try? await git(project)("symbolic-ref", "--short", "HEAD")
            return ThreadPlace(folder: project, branch: branch)
        }
        let worktree = try await Worktree.create(
            for: thread, titled: title, project: project, under: home.worktrees, environment)
        return ThreadPlace(folder: worktree.folder, branch: worktree.branch)
    }

    /// Only a new worktree is set up. The person's own folder already is.
    public func setUp(_ folder: String) async throws -> String? {
        isWorktree(folder) ? try await ProjectSetup.run(in: folder, environment) : nil
    }

    public func save(_ thread: ThreadID, in folder: String, turn: Int, _ moment: TurnMoment) async throws -> String? {
        guard await git(folder).isRepository else { return nil }
        return try await TurnSnapshot(folder: folder, environment).save(thread, turn: turn, moment.rawValue)
    }

    public func undo(_ turn: ThreadState.SavedTurn, in folder: String) async throws -> [String] {
        try await UndoTurn(folder: folder, environment: environment).undo(before: turn.before, after: turn.after)
    }

    public func changes(in thread: ThreadState, _ range: ChangeRange) async throws -> ChangeList {
        guard await git(thread.folder).isRepository else { return ChangeList(files: [], note: Self.noGitNote) }
        guard let (old, new) = try await ends(of: thread, range) else { return ChangeList(files: []) }
        return try await ChangeReader(git: git(thread.folder)).files(from: old, to: new)
    }

    public func lines(of path: String, in thread: ThreadState, _ range: ChangeRange, ignoringSpace: Bool) async throws
        -> ChangedLines
    {
        guard let (old, new) = try await ends(of: thread, range) else { return ChangedLines(lines: []) }
        return try await ChangeReader(git: git(thread.folder)).lines(
            of: path, from: old, to: new, ignoringSpace: ignoringSpace)
    }

    public func read(_ path: String, in folder: String) throws -> Data { try WorkspaceFile(folder: folder).read(path) }

    public func find(_ letters: String, in folder: String) async throws -> [String] {
        try await WorkspaceFile(folder: folder).find(letters, environment)
    }

    public func close(_ thread: ThreadState) async -> String? {
        await TurnSnapshot(folder: thread.folder, environment).forget(thread.id)
        guard isWorktree(thread.folder) else { return nil }
        do { try await Worktree.remove(thread.folder, environment) } catch {
            return "The thread was deleted, but its folder was kept at \(thread.folder). \(error)"
        }
        return nil
    }

    public func addImage(_ data: Data, ending: String) throws -> String {
        guard data.count <= WorkspaceFile.maxBytes else { throw WorkspaceProblem.tooLarge("This picture") }
        let ending = ending.lowercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        let name = "\(UUID()).\(ending.isEmpty ? "png" : ending)"
        try PrivateFile.write(data, to: home.images.appending(path: name))
        return name
    }

    public func image(_ name: String) throws -> URL {
        // Only the last part of the name is used, so it cannot lead anywhere else.
        let file = home.images.appending(path: URL(filePath: name).lastPathComponent)
        guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return file
    }

    private func ends(of thread: ThreadState, _ range: ChangeRange) async throws -> (String, String)? {
        if range == .lastTurn, let saved = thread.savedTurn { return (saved.before, saved.after) }
        let snapshot = TurnSnapshot(folder: thread.folder, environment)
        guard range == .wholeThread, let old = try? await snapshot.beginning(of: thread.id) else { return nil }
        return (old, try await snapshot.save())
    }

    private func git(_ folder: String) -> GitCommand { GitCommand(folder: folder, environment: environment) }

    private func isWorktree(_ folder: String) -> Bool {
        URL(filePath: folder).resolvingSymlinksInPath().path(percentEncoded: false)
            .hasPrefix(home.worktrees.resolvingSymlinksInPath().path(percentEncoded: false))
    }
}
