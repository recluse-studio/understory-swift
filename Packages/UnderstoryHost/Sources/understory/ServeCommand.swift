// Runs a host until it is told to stop.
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
