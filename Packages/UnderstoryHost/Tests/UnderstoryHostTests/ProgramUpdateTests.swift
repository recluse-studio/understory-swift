// Proves that a running host becomes its new version when the program is replaced, but never in the middle of work.
import Foundation
import Testing
import UnderstoryKit

@testable import UnderstoryHost

struct ProgramUpdateTests {
    @Test(.timeLimit(.minutes(1))) func hostBecomesItsNewVersion() async throws {
        let home = FileManager.default.temporaryDirectory.appending(path: "update-\(UUID())")
        defer { try? FileManager.default.removeItem(at: home) }
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        var settings = HostSettings()
        settings.allowsOtherDevices = false
        try JSONEncoder.history.encode(settings).write(to: home.appending(path: "settings.json"))
        let place = home.appending(path: "understory-copy")
        let served = try BuiltProgram(copiedTo: place, of: "understory", home: home).start(["serve", "--port", "0"])
        #expect(await served.nextLine()?.hasPrefix("Understory is running on ") == true)
        let before = try Self.process(home)
        let token = try String(contentsOf: HostAddress.tokenFile(in: home), encoding: .utf8)

        try FileManager.default.removeItem(at: place)
        try FileManager.default.copyItem(
            atPath: BuiltProgram.find("understory"), toPath: place.path(percentEncoded: false))
        #expect(await served.nextLine()?.hasPrefix("Understory is running on ") == true, "It did not start again")
        #expect(try Self.process(home) == before, "The system would have lost sight of it")
        #expect(try String(contentsOf: HostAddress.tokenFile(in: home), encoding: .utf8) != token)
        kill(before, SIGTERM)
        #expect(await served.nextLine() == nil)
        #expect(await served.result().0 == 0)
    }

    @Test(.timeLimit(.minutes(1))) func workIsNeverCutShort() async throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "program-\(UUID())")
        defer { try? FileManager.default.removeItem(at: file) }
        func write(_ text: String) throws {
            try Data(text.utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes(
                [.posixPermissions: 0o700], ofItemAtPath: file.path(percentEncoded: false))
        }
        try write("old")
        let update = ProgramUpdate(path: file.path(percentEncoded: false))
        let asked = Count()
        try write("newer")
        await update.wait(every: .milliseconds(5)) { await asked.next() > 3 }
        #expect(await asked.value == 4)
    }

    private static func process(_ home: URL) throws -> Int32 {
        try JSONDecoder().decode(HostAddress.self, from: Data(contentsOf: HostAddress.file(in: home))).process
    }

    private actor Count {
        private(set) var value = 0
        func next() -> Int {
            value += 1
            return value
        }
    }
}
