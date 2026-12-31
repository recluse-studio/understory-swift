// Runs a host until it is told to stop, with real agents or with the practice agent.
@preconcurrency import Dispatch
import Foundation
import UnderstoryHost
import UnderstoryKit

enum ServeCommand {
    static func serve(_ words: CommandWords, _ home: HostHome) async throws {
        try words.check(allows: ["port"])
        let host = try await HostLifetime.start(home: home, port: words.number("port") ?? ThreadServer.defaultPort)
        let address = await host.address
        say("Understory is running on \(address.name), port \(address.port). Press Control-C to stop.")
        await waitForStop()
        await host.stop()
    }

    static func practice(_ words: CommandWords) async throws {
        try words.check(allows: ["port", "scene", "check"])
        if words.has("check") { return try await check() }
        let name = words.option("scene") ?? PracticeScene.sixThreads.rawValue
        guard let scene = PracticeScene(rawValue: name) else {
            throw CommandProblem(
                "There is no scene called \(name). Choose: \(PracticeScene.allCases.map(\.rawValue).joined(separator: ", "))."
            )
        }
        let given = ProcessInfo.processInfo.environment["UNDERSTORY_HOME"]
        let folder =
            given.map { URL(filePath: $0) }
            ?? FileManager.default.temporaryDirectory.appending(path: "understory-practice-\(UUID())")
        let host = try await HostLifetime.practice(
            home: HostHome(folder: folder), scene: scene, port: words.number("port") ?? 0)
        let path = folder.path(percentEncoded: false)
        say("Practice is running on port \(await host.address.port). Nothing in it is real. Press Control-C to stop.")
        if given == nil { say("In another window, use it with: UNDERSTORY_HOME=\"\(path)\" understory threads") }
        await waitForStop()
        await host.stop()
        if given == nil { try? FileManager.default.removeItem(at: folder) }
    }

    /// Plays the lesson inside this program and prints the report other programs read.
    private static func check() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "understory-check-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let practice = try await PracticeHost(folder: folder)
        let connection = HostConnection(PracticeLine.computer) { _ in PracticeLine(practice.supervisor) }
        let report = await PracticeCheck.run(over: connection)
        say(String(decoding: try JSONEncoder().encode(report), as: UTF8.self))
        if !report.isFinished { exit(1) }
    }

    private static func say(_ text: String) {
        // Written at once, so a program that started the host sees it.
        FileHandle.standardOutput.write(Data("\(text)\n".utf8))
    }

    /// Waits for Control-C, or for the system to ask.
    private static func waitForStop() async {
        let signals = AsyncStream<Void> { stream in
            let sources = [SIGINT, SIGTERM, SIGHUP].map { number in
                signal(number, SIG_IGN)
                let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
                source.setEventHandler { stream.yield() }
                source.resume()
                return source
            }
            stream.onTermination = { _ in for source in sources { source.cancel() } }
        }
        for await _ in signals { return }
    }
}
