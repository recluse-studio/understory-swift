// Runs git with a list of arguments, never a shell string, and a limit on how long it may take.
import Foundation

struct GitCommand: Sendable {
    let folder: String
    let environment: AgentEnvironment
    private static let limit: Duration = .seconds(120)
    /// Bytes are kept exactly as they are, whatever the person's own settings.
    private static let exactBytes = [
        "-c", "core.autocrlf=false", "-c", "core.safecrlf=false", "-c", "core.quotepath=false", "-c",
        "advice.addEmbeddedRepo=false", "-c", "gc.auto=0",
    ]

    func callAsFunction(_ arguments: String..., index: URL? = nil, input: String? = nil) async throws -> String {
        try await run(arguments, index: index, input: input)
    }

    func run(_ arguments: [String], index: URL? = nil, input: String? = nil) async throws -> String {
        guard let git = environment.find("git") else { throw WorkspaceProblem.noGit }
        var variables = environment.variables
        for name in variables.keys where name.hasPrefix("GIT_") { variables[name] = nil }
        variables["GIT_TERMINAL_PROMPT"] = "0"
        variables["GIT_OPTIONAL_LOCKS"] = "0"
        variables["GIT_INDEX_FILE"] = index?.path(percentEncoded: false)
        let process = try ChildProcess(git, Self.exactBytes + arguments, folder: folder, environment: variables)
        let clock = Task {
            try await Task.sleep(for: Self.limit)
            await process.end()
        }
        defer { clock.cancel() }
        async let said = Self.everything(process)
        if let input { try? await process.write(exactly: input) }
        await process.closeInput()
        let output = await said
        let (code, errors) = await process.result()
        guard code == 0 else {
            throw WorkspaceProblem.git(
                command: arguments.first ?? "", reason: errors.isEmpty ? "exit code \(code)" : errors)
        }
        return output
    }

    private static func everything(_ process: ChildProcess) async -> String {
        var lines: [String] = []
        while let line = await process.nextLine() { lines.append(line) }
        return lines.joined(separator: "\n")
    }

    /// Whether the folder is inside a repository.
    var isRepository: Bool {
        get async { (try? await self("rev-parse", "--is-inside-work-tree")) == "true" }
    }
}

/// Why work in a folder could not go on, in words that say what to do.
enum WorkspaceProblem: Error, Equatable, CustomStringConvertible {
    case noGit
    case noCommits
    case git(command: String, reason: String)
    case setupFailed(output: String)
    case changedSince([String])
    case nothingToUndo
    case outside(String)
    case tooLarge(String)
    case unsaved

    var description: String {
        switch self {
        case .noGit: "Git is not installed on this computer. Install it, or work in the project's own folder."
        case .noCommits: "This project has no commits yet. Make a first commit, or work in the project's own folder."
        case .git(let command, let reason): "Git could not \(command): \(reason)"
        case .setupFailed(let output): "This project's setup file failed. It said:\n\(output)"
        case .changedSince(let files):
            "Nothing was undone. These files changed after the turn ended: \(files.joined(separator: ", "))"
        case .nothingToUndo: "There is no saved turn to undo."
        case .outside(let path): "\(path) is outside this thread's folder."
        case .tooLarge(let path): "\(path) is larger than 20 MB."
        case .unsaved: "This thread's folder has work that is not committed, so it was kept."
        }
    }
}
