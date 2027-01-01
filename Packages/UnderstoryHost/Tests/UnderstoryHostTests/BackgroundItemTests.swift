// Proves that the host is found again after it moves, and that one at work is never restarted.
#if os(macOS)
    import Foundation
    import Testing

    @testable import UnderstoryHost

    struct BackgroundItemTests {
        /// Stands in for the system's own tool, and writes down what it was asked.
        private static let tool = """
            #!/bin/sh
            here=$(dirname "$0")
            echo "$1" >> "$here/asked"
            case "$1" in
                print) [ -f "$here/on" ] && echo "	state = running" || exit 113 ;;
                bootstrap) touch "$here/on" ;;
                bootout) rm -f "$here/on" ;;
            esac
            """

        @Test func aMovedHostIsFoundAgain() async throws {
            let home = FileManager.default.temporaryDirectory.appending(path: "background-\(UUID())")
            defer { try? FileManager.default.removeItem(at: home) }
            try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
            let tool = home.appending(path: "launchctl")
            try Self.tool.write(to: tool, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
            let environment = AgentEnvironment(["PATH": "\(home.path):/usr/bin:/bin"])
            func item(_ program: String) -> BackgroundItem {
                BackgroundItem(program: program, environment: environment, userHome: home)
            }
            func starts() throws -> Int {
                try String(contentsOf: home.appending(path: "asked"), encoding: .utf8)
                    .split(separator: "\n").count { $0 == "bootstrap" }
            }

            #expect(try await item("/Downloads/understory").install())
            #expect(try await !item("/Downloads/understory").install())
            #expect(try starts() == 1)

            // The app moves while an agent works: the new place is written down, and nothing restarts.
            let moved = item("/Applications/understory")
            #expect(try await moved.install())
            #expect(try Data(contentsOf: moved.file) == moved.contents)
            #expect(try starts() == 1)

            // The next time it is not running, it starts from the new place.
            try FileManager.default.removeItem(at: home.appending(path: "on"))
            #expect(try await moved.install())
            #expect(try starts() == 2)
            try await moved.uninstall()
            #expect(!moved.isInstalled)
        }
    }
#endif
