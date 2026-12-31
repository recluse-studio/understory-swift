// Proves that undoing a turn puts back every byte and never touches the project itself.
import Foundation
import Testing
import UnderstoryKit

@testable import UnderstoryHost

struct UndoTurnTests {
    @Test(.timeLimit(.minutes(1))) func undoRestoresFilesWithoutTouchingTheProject() async throws {
        let place = FileManager.default.temporaryDirectory.appending(path: "undo-\(UUID())").resolvingSymlinksInPath()
        defer { try? FileManager.default.removeItem(at: place) }
        let project = place.appending(path: "Tide Tables")
        let environment = AgentEnvironment(ProcessInfo.processInfo.environment)
        let git = GitCommand(folder: project.path(percentEncoded: false), environment: environment)
        try await makeProject(project, git)
        let before = try await facts(project, git)

        // Two threads, each in a folder of its own.
        var worktrees: [Worktree] = []
        for title in ["Fix the harbour chart!", "Écrire"] {
            worktrees.append(
                try await Worktree.create(
                    for: ThreadID(), titled: title, project: project.path(percentEncoded: false),
                    under: place.appending(path: "worktrees"), environment))
        }
        #expect(
            worktrees[0].folder != worktrees[1].folder
                && worktrees[0].branch.hasPrefix("understory/fix-the-harbour-chart-"))
        #expect(try await ProjectSetup.run(in: worktrees[0].folder, environment) == "ready")

        // One turn edits, adds, deletes and renames, on top of work that was not committed.
        let thread = ThreadID()
        let folder = URL(filePath: worktrees[0].folder, directoryHint: .isDirectory)
        try Data("not committed\n".utf8).write(to: folder.appending(path: "draft.txt"))
        try Data([0, 255, 13, 10, 7]).write(to: folder.appending(path: "kept.bin"))
        let snapshot = TurnSnapshot(folder: worktrees[0].folder, environment)
        let filesBefore = try contents(folder)
        let old = try await snapshot.save(thread, turn: 1, "before")
        try takeTurn(in: folder)
        let new = try await snapshot.save(thread, turn: 1, "after")

        let reader = ChangeReader(git: snapshot.git)
        let list = try await reader.files(from: old, to: new)
        #expect(
            Dictionary(uniqueKeysWithValues: list.files.map { ($0.path, $0.kind) }) == [
                "src/tide.txt": .edited, "src/new/deep.txt": .added, "gone.txt": .deleted, "naïve name.md": .renamed,
                "kept.bin": .edited,
            ])
        #expect(list.files.first { $0.path == "kept.bin" }?.isText == false)
        let lines = try await reader.lines(of: "src/tide.txt", from: old, to: new)
        #expect(lines.lines.filter { $0.kind != .same }.map(\.text) == ["high 3", "high 4"])
        #expect(try await snapshot.beginning(of: thread) == old)

        // A file changed after the turn stops the undo before it starts.
        let undo = UndoTurn(folder: worktrees[0].folder, environment: environment)
        let edited = try Data(contentsOf: folder.appending(path: "src/tide.txt"))
        try Data("mine\n".utf8).write(to: folder.appending(path: "src/tide.txt"))
        let mixed = try contents(folder)
        await #expect(throws: WorkspaceProblem.changedSince(["src/tide.txt"])) {
            try await undo.undo(before: old, after: new)
        }
        #expect(try contents(folder) == mixed)
        try edited.write(to: folder.appending(path: "src/tide.txt"))

        #expect(try await undo.undo(before: old, after: new).count == 6)
        let filesAfter = try contents(folder)
        #expect(filesAfter == filesBefore.merging(["ignored.log": Data("made in the turn\n".utf8)]) { $1 })

        // The project's files, index and branches are as they were, apart from the threads' own branches.
        #expect(try await facts(project, git) == before)
        await #expect(throws: WorkspaceProblem.unsaved) { try await Worktree.remove(worktrees[0].folder, environment) }
        try await Worktree.remove(worktrees[1].folder, environment)
        #expect(!FileManager.default.fileExists(atPath: worktrees[1].folder))
        #expect(
            await GitCommand(folder: place.path(percentEncoded: false), environment: environment).isRepository == false)
        #expect(throws: WorkspaceProblem.outside("../../../secret")) {
            try WorkspaceFile(folder: worktrees[0].folder).read("../../../secret")
        }
    }

    private func makeProject(_ project: URL, _ git: GitCommand) async throws {
        try FileManager.default.createDirectory(at: project.appending(path: "src"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(
            at: project.appending(path: ".understory"), withIntermediateDirectories: true)
        let files = [
            "src/tide.txt": "low 1\nhigh 3\nlow 1\n", "gone.txt": "bye\n", "old name.md": "one\ntwo\nthree\nfour\n",
            ".gitignore": "*.log\n", ".understory/setup": "#!/bin/sh\necho ready\n",
        ]
        for (name, text) in files { try Data(text.utf8).write(to: project.appending(path: name)) }
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: project.appending(path: ".understory/setup").path(percentEncoded: false))
        _ = try await git("init", "--quiet", "-b", "main")
        _ = try await git("add", "--all")
        _ = try await git.run([
            "-c", "user.name=T", "-c", "user.email=t@localhost", "-c", "commit.gpgsign=false", "commit", "--quiet",
            "-m", "Start",
        ])
        try Data("staged\n".utf8).write(to: project.appending(path: "staged.txt"))
        _ = try await git("add", "staged.txt")
        try Data("not staged\n".utf8).write(to: project.appending(path: "gone.txt"))
    }

    private func takeTurn(in folder: URL) throws {
        let files = FileManager.default
        try Data("low 1\nhigh 4\nlow 1\n".utf8).write(to: folder.appending(path: "src/tide.txt"))
        try files.createDirectory(at: folder.appending(path: "src/new"), withIntermediateDirectories: true)
        try Data("deep\n".utf8).write(to: folder.appending(path: "src/new/deep.txt"))
        try files.removeItem(at: folder.appending(path: "gone.txt"))
        try files.moveItem(at: folder.appending(path: "old name.md"), to: folder.appending(path: "naïve name.md"))
        try Data([1, 2, 0, 3]).write(to: folder.appending(path: "kept.bin"))
        try Data("made in the turn\n".utf8).write(to: folder.appending(path: "ignored.log"))
    }

    /// Every file and its bytes, and every folder, apart from git's own.
    private func contents(_ folder: URL) throws -> [String: Data] {
        let paths = try FileManager.default.subpathsOfDirectory(atPath: folder.path(percentEncoded: false))
        return try paths.filter { !$0.hasPrefix(".git/") && $0 != ".git" }.reduce(into: [:]) { found, path in
            var isFolder: ObjCBool = false
            let place = folder.appending(path: path)
            _ = FileManager.default.fileExists(atPath: place.path(percentEncoded: false), isDirectory: &isFolder)
            found[path] = isFolder.boolValue ? Data("folder".utf8) : try Data(contentsOf: place)
        }
    }

    private func facts(_ project: URL, _ git: GitCommand) async throws -> [String: Data] {
        var facts = try contents(project)
        facts["index"] = try Data(contentsOf: project.appending(path: ".git/index"))
        facts["HEAD"] = Data(try await git("rev-parse", "HEAD").utf8)
        let branches = try await git("branch", "--format=%(refname) %(objectname)").split(separator: "\n")
        facts["branches"] = Data(branches.filter { !$0.hasPrefix("refs/heads/understory/") }.joined().utf8)
        return facts
    }
}
