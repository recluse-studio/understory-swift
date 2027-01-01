// Registers the host to start by itself when a person signs in, follows it when it moves, and removes only what it added.
import Foundation

public struct BackgroundItem: Sendable {
    public static let label = "studio.recluse.understory.host"
    private let environment: AgentEnvironment
    private let program: String
    private let userHome: URL

    public init(
        program: String, environment: AgentEnvironment, userHome: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.program = program
        self.environment = environment
        self.userHome = userHome
    }

    /// The file that tells the system about the host.
    public var file: URL {
        #if os(macOS)
            userHome.appending(path: "Library/LaunchAgents/\(Self.label).plist")
        #else
            userHome.appending(path: ".config/systemd/user/understory.service")
        #endif
    }

    public var isInstalled: Bool { FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) }

    var contents: Data {
        get throws {
            #if os(macOS)
                let settings: [String: Any] = [
                    "Label": Self.label, "ProgramArguments": [program, "serve"], "RunAtLoad": true,
                    "KeepAlive": ["SuccessfulExit": false], "ProcessType": "Interactive",
                    // Puts the app's own name beside it in System Settings.
                    "AssociatedBundleIdentifiers": ["studio.recluse.understory"],
                ]
                return try PropertyListSerialization.data(fromPropertyList: settings, format: .xml, options: 0)
            #else
                return Data(
                    """
                    [Unit]
                    Description=Understory host

                    [Service]
                    ExecStart="\(program)" serve
                    Restart=on-failure

                    [Install]
                    WantedBy=default.target

                    """.utf8)
            #endif
        }
    }

    /// Writes down where the host is now, and starts it if it is not running. One that runs is left to its agents.
    /// False when there was nothing to do.
    @discardableResult
    public func install() async throws -> Bool {
        let isWritten = try isInstalled && Data(contentsOf: file) == contents
        let isRunning = await isRunning
        guard !isWritten || !isRunning else { return false }
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: file, options: .atomic)
        guard !isRunning else { return true }
        #if os(macOS)
            _ = try? await run("launchctl", ["bootout", "gui/\(getuid())/\(Self.label)"])
            try await run("launchctl", ["bootstrap", "gui/\(getuid())", file.path(percentEncoded: false)])
        #else
            try await run("systemctl", ["--user", "daemon-reload"])
            try await run("systemctl", ["--user", "enable", "--now", "understory.service"])
        #endif
        return true
    }

    private var isRunning: Bool {
        get async {
            #if os(macOS)
                let said = try? await run("launchctl", ["print", "gui/\(getuid())/\(Self.label)"])
                return said?.contains { $0.trimmingCharacters(in: .whitespaces) == "state = running" } ?? false
            #else
                return (try? await run("systemctl", ["--user", "is-active", "understory.service"])) != nil
            #endif
        }
    }

    public func uninstall() async throws {
        guard isInstalled else { return }
        #if os(macOS)
            _ = try? await run("launchctl", ["bootout", "gui/\(getuid())/\(Self.label)"])
        #else
            _ = try? await run("systemctl", ["--user", "disable", "--now", "understory.service"])
        #endif
        try FileManager.default.removeItem(at: file)
    }

    @discardableResult
    private func run(_ name: String, _ arguments: [String]) async throws -> [String] {
        guard let path = environment.find(name) else { throw CocoaError(.fileNoSuchFile) }
        let process = try ChildProcess(path, arguments, folder: "/", environment: environment.variables)
        await process.closeInput()
        var lines: [String] = []
        while let line = await process.nextLine() { lines.append(line) }
        let (code, errors) = await process.result()
        guard code == 0 else { throw BackgroundProblem(description: "\(name) said: \(errors)") }
        return lines
    }
}

struct BackgroundProblem: Error, CustomStringConvertible { let description: String }
