// Decides what an agent's program inherits: the person's own PATH, and no key that would be billed by use.
import Foundation

public struct AgentEnvironment: Sendable, Equatable {
    public let variables: [String: String]

    private static let meteredKeys = [
        "ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "OPENAI_API_KEY", "GEMINI_API_KEY", "GOOGLE_API_KEY",
        "CODEX_API_KEY",
    ]
    /// Set by an agent for its own children. A new agent must not think it is one.
    private static let agentMarks = [
        "CLAUDECODE", "CLAUDE_CODE_ENTRYPOINT", "CLAUDE_CODE_SESSION_ID", "CODEX_THREAD_ID",
    ]

    public init(_ inherited: [String: String], path: String? = nil) {
        var variables = inherited
        for name in Self.meteredKeys + Self.agentMarks { variables[name] = nil }
        if let path { variables["PATH"] = path }
        self.variables = variables
    }

    /// An app opened from the Dock has a bare PATH, so ask the login shell for the real one.
    public static func current() async -> AgentEnvironment {
        let inherited = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path(percentEncoded: false)
        let path = await loginPath(inherited) ?? inherited["PATH"] ?? ""
        return AgentEnvironment(inherited, path: withUsualFolders(path, home: home))
    }

    /// Where the agents' own installers put them. They are looked in last, so an agent installed a moment ago is found,
    /// and so is every agent when a busy computer or a privacy question keeps the shell from answering.
    static func withUsualFolders(_ path: String, home: String) -> String {
        let home = home.hasSuffix("/") ? String(home.dropLast()) : home
        var folders = path.split(separator: ":").map(String.init)
        let usual =
            ["\(home)/.local/bin", "\(home)/.opencode/bin", "\(home)/.npm-global/bin", "\(home)/.bun/bin"]
            + ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
        for folder in usual where !folders.contains(folder) { folders.append(folder) }
        return folders.joined(separator: ":")
    }

    private static func loginPath(_ inherited: [String: String]) async -> String? {
        let shell = inherited["SHELL"] ?? "/bin/sh"
        let mark = "understory-path:"
        guard
            let process = try? ChildProcess(
                shell, ["-ilc", "printf '\\n\(mark)%s\\n' \"$PATH\""], folder: "/", environment: inherited)
        else { return nil }
        await process.closeInput()
        let limit = Task {
            try await Task.sleep(for: .seconds(8))
            await process.end()
        }
        var path: String?
        while let line = await process.nextLine() {
            if line.hasPrefix(mark) { path = String(line.dropFirst(mark.count)) }
        }
        limit.cancel()
        await process.end()
        return path?.isEmpty == false ? path : nil
    }

    /// The full path of a program, looked up as a shell would.
    public func find(_ program: String) -> String? {
        if program.contains("/") { return FileManager.default.isExecutableFile(atPath: program) ? program : nil }
        let folders = (variables["PATH"] ?? "/usr/bin:/bin").split(separator: ":")
        return folders.map { "\($0)/\(program)" }.first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}
