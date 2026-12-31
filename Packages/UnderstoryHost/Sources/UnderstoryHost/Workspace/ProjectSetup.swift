// Runs a project's own setup file once in each new worktree.
import Foundation

enum ProjectSetup {
    static let file = ".understory/setup"

    /// Returns what the file said, or nil when the project has none.
    static func run(in folder: String, _ environment: AgentEnvironment) async throws -> String? {
        let path = URL(filePath: folder).appending(path: file).path(percentEncoded: false)
        guard FileManager.default.isExecutableFile(atPath: path) else { return nil }
        let process = try ChildProcess(path, [], folder: folder, environment: environment.variables)
        await process.closeInput()
        var lines: [String] = []
        while let line = await process.nextLine() { lines = (lines + [line]).suffix(200) }
        let (code, errors) = await process.result()
        let output = (lines + [errors]).filter { !$0.isEmpty }.joined(separator: "\n")
        guard code == 0 else {
            throw WorkspaceProblem.setupFailed(output: output.isEmpty ? "exit code \(code)" : output)
        }
        return output
    }
}
