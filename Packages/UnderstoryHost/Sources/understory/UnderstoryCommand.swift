// The understory command: runs a host, and reads and runs its threads from a terminal.
import Foundation
import UnderstoryHost

@main
struct UnderstoryCommand {
    private static let help = """
        understory serve [--port 47519]            Run the host on this computer
        understory install | uninstall             Start the host when you sign in, or stop doing so
        understory threads                         List threads, waiting ones first
        understory show <thread> [--wait]          Read a thread
        understory start "What to do" [--project <folder>] [--agent claude|codex|antigravity|opencode]
                         [--model <name>] [--effort <level>] [--permission ask|auto|full] [--here] [--wait]
        understory send <thread> "Message" [--now] [--wait]
        understory answer <thread> <answer> [--wait]
        understory stop <thread>
        understory allow [<name>]                  Let in the next iPhone or iPad that asks
        understory devices [--revoke <name>]
        understory doctor                          Check that everything is ready
        understory practice [--scene six-threads]  Try it with a pretend agent
        understory practice --check                Play one practice thread and report how it went

        A thread is named by the first letters of its ID. Add --json to threads, show, start, send, answer,
        devices and doctor for other programs. --here works in the project's own folder.
        """

    static func main() async {
        do {
            var words = try CommandWords(Array(CommandLine.arguments.dropFirst()))
            let command = words.has("help") || words.words.isEmpty ? "help" : try words.next("a command")
            try await run(command, words)
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }

    private static func run(_ command: String, _ words: CommandWords) async throws {
        let home = HostHome()
        switch command {
        case "help": print(help)
        case "serve": try await ServeCommand.serve(words, home)
        case "practice": try await ServeCommand.practice(words)
        case "install": try await BackgroundCommands.install(words)
        case "uninstall": try await BackgroundCommands.uninstall(words)
        case "doctor": try await BackgroundCommands.doctor(words, home)
        default: try await ask(command, words, home)
        }
    }

    /// The commands that need a running host.
    private static func ask(_ command: String, _ words: CommandWords, _ home: HostHome) async throws {
        let commands: [String: @Sendable (CommandWords, HostClient) async throws -> Void] = [
            "threads": ThreadCommands.threads, "show": ThreadCommands.show, "start": ThreadCommands.start,
            "send": ThreadCommands.send, "answer": ThreadCommands.answer, "stop": ThreadCommands.stop,
            "allow": DeviceCommands.allow, "devices": DeviceCommands.devices,
        ]
        guard let action = commands[command] else {
            throw CommandProblem("There is no \(command) command. See: understory help")
        }
        let client = try await HostClient.connect(home)
        try await action(words, client)
        await client.close()
    }
}
