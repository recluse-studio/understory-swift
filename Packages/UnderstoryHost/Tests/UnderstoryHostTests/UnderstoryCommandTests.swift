// Proves that the built command runs a host, runs a thread on it from start to finish, and leaves nothing behind.
import Foundation
import Testing
import UnderstoryKit
import UnderstoryTesting

@testable import UnderstoryHost

struct UnderstoryCommandTests {
    @Test(.timeLimit(.minutes(1))) func commandRunsAThreadAgainstALiveHost() async throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "command-\(UUID())")
        defer { try? FileManager.default.removeItem(at: home) }
        let understory = try BuiltProgram("understory", home: home)

        // A real host starts, refuses a second one, and stops when asked.
        // It keeps to this computer, so a test is never announced to the network.
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        var settings = HostSettings()
        settings.allowsOtherDevices = false
        try JSONEncoder.history.encode(settings).write(to: home.appending(path: "settings.json"))
        let served = try understory.start(["serve", "--port", "0"])
        #expect(await served.nextLine()?.hasPrefix("Understory is running on ") == true)
        let process = try #require(await served.nextAddress(in: home)).process
        let second = try await understory.run("serve", "--port", "0")
        #expect(second.code == 1 && second.complaint.contains("already running on this computer as process \(process)"))
        #expect(try await understory.run("threads").printed.hasPrefix("No threads yet."))
        #expect(await Self.stop(process, served) == 0)
        #expect(try await understory.run("threads").complaint.contains("Start it with: understory serve"))

        // A scripted agent runs a whole thread through the same commands.
        let scripted = try await HostLifetime.start(home: HostHome(folder: home), port: 0, name: "Harbour") { changed in
            let host = try await PracticeHost(folder: home, settingsChanged: changed)
            var settings = await host.supervisor.settings.settings
            settings.allowsOtherDevices = false
            try await host.supervisor.settings.save(settings)
            return (host.supervisor, TailscaleOwner(environment: AgentEnvironment([:])))
        }
        let message = "Fix the tide times that are an hour early"
        let asked = try await understory.run("start", message, "--project", "Harbour", "--wait")
        let threads = try await understory.run("threads", "--json").printed
        let list = try #require(try JSONSerialization.jsonObject(with: Data(threads.utf8)) as? [[String: Any]])
        let id = try #require(list.first?["id"] as? String).prefix(8).lowercased()
        #expect(asked.printed == Self.waiting(id))
        let done = try await understory.run("answer", id, "allow", "--wait")
        #expect(done.printed == Self.finished)
        #expect(try await understory.run("show", id).printed == Self.finished)
        #expect(try await understory.run("answer", id, "allow").complaint.contains("not waiting for an answer"))
        #expect(
            try await understory.run("threads", "--colour", "red").complaint.contains("There is no --colour option"))

        // A new device asks, and the allow command lets it in.
        let allowing = Task { try await understory.run("allow").printed }
        let address = try #require(HostAddress.local(in: home))
        let host = FoundHost(id: "host", name: "Practice", addresses: ["127.0.0.1"], port: address.port)
        let phone = HostConnection(PairedComputer(asking: host, deviceName: "Harbour iPhone")) {
            try await CommandChannel.open(to: $0)
        }
        await phone.start()
        #expect(try await allowing.value.hasSuffix("Harbour iPhone is connected."))
        await phone.stop()
        #expect(try await understory.run("devices").printed.contains("Harbour iPhone"))
        let doctor = try await understory.run("doctor").printed
        #expect(doctor.contains("The host is running on port ") && !doctor.contains("Fix the tide"))
        await scripted.stop()
        #expect(kill(process, 0) != 0, "A host was left running")
    }

    private static func stop(_ process: Int32, _ child: ChildProcess) async -> Int32 {
        kill(process, SIGTERM)
        while await child.nextLine() != nil {}
        return await child.result().0
    }

    private static func waiting(_ id: String) -> String {
        """
        Fix the tide times that are an hour early
        Needs you · practice · /Practice/Harbour

        You:
          Fix the tide times that are an hour early

        The times ignore summer time. I will run the tests to see which ones fail.

        - Read Sources/TideTable.swift

        The agent asks to run this in /Practice/Harbour:
          swift test --filter TideTableTests

        Answer with:
          understory answer \(id) allow
          understory answer \(id) deny
        """
    }

    private static let finished = """
        Fix the tide times that are an hour early
        Ready · practice · /Practice/Harbour

        You:
          Fix the tide times that are an hour early

        The times ignore summer time. I will run the tests to see which ones fail.

        - Read Sources/TideTable.swift

        The agent asks to run this in /Practice/Harbour:
          swift test --filter TideTableTests
        Answer: Allow

        - Ran swift test --filter TideTableTests

        The tide times are right again, and all 12 tests pass.
        """
}

extension ChildProcess {
    /// Reads the address a host has just published.
    fileprivate func nextAddress(in home: URL) throws -> HostAddress? {
        try JSONDecoder().decode(HostAddress.self, from: Data(contentsOf: HostAddress.file(in: home)))
    }
}
