// Runs a host until it is told to stop.
@preconcurrency import Dispatch
import Foundation
import UnderstoryHost
import UnderstoryKit

enum ServeCommand {
    static func serve(_ words: CommandWords, _ home: HostHome) async throws {
        try words.check(allows: ["port"])
        let update = Bundle.main.executablePath.map(ProgramUpdate.init(path:))
        let host = try await HostLifetime.start(home: home, port: words.number("port") ?? ThreadServer.defaultPort)
        let address = await host.address
        say("Understory is running on \(address.name), port \(address.port). Press Control-C to stop.")
        let isReplaced = await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                await waitForStop(); return false
            }
            if let update {
                group.addTask {
                    await update.wait { await host.isIdle }; return true
                }
            }
            defer { group.cancelAll() }
            return await group.next() ?? false
        }
        await host.stop()
        guard isReplaced else { return }
        update?.begin()
        // A failure, so the system starts the new program instead.
        throw CommandProblem("Understory was updated, and could not start again by itself.")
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
