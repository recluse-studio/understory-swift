// Registers the host to start by itself when a person signs in, and removes only what it added.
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

    public func install() async throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try contents.write(to: file, options: .atomic)
        #if os(macOS)
            try await run("launchctl", ["bootstrap", "gui/\(getuid())", file.path(percentEncoded: false)])
        #else
            try await run("systemctl", ["--user", "daemon-reload"])
            try await run("systemctl", ["--user", "enable", "--now", "understory.service"])
        #endif
    }

    public func uninstall() async throws {
        guard isInstalled else { return }
        #if os(macOS)
            try? await run("launchctl", ["bootout", "gui/\(getuid())/\(Self.label)"])
        #else
            try? await run("systemctl", ["--user", "disable", "--now", "understory.service"])
        #endif
        try FileManager.default.removeItem(at: file)
    }

    private func run(_ name: String, _ arguments: [String]) async throws {
        guard let path = environment.find(name) else { throw CocoaError(.fileNoSuchFile) }
        let process = try ChildProcess(path, arguments, folder: "/", environment: environment.variables)
        await process.closeInput()
        while await process.nextLine() != nil {}
        let (code, errors) = await process.result()
        guard code == 0 else { throw BackgroundProblem(description: "\(name) said: \(errors)") }
    }
}

struct BackgroundProblem: Error, CustomStringConvertible { let description: String }
