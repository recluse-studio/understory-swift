// Carries out the commands that install, remove and check the host.
import Foundation
import UnderstoryHost

enum BackgroundCommands {
    static func install(_ words: CommandWords) async throws {
        try words.check(allows: [])
        let item = try await item()
        guard !item.isInstalled else {
            return print("Understory already starts by itself. Remove that with: understory uninstall")
        }
        try await item.install()
        print("Understory now starts when you sign in, and is running. Remove it with: understory uninstall")
    }

    static func uninstall(_ words: CommandWords) async throws {
        try words.check(allows: [])
        let item = try await item()
        guard item.isInstalled else { return print("Understory is not set to start by itself.") }
        try await item.uninstall()
        print("Understory no longer starts by itself. Your threads and projects are untouched.")
    }

    static func doctor(_ words: CommandWords, _ home: HostHome) async throws {
        try words.check(allows: ["json"])
        let findings = await HostDoctor(home: home, environment: .current()).examine()
        guard !words.has("json") else { return print(try ThreadPrinter.json(findings)) }
        for finding in findings { print("\(finding.isRight ? "Right" : "To do")  \(finding.text)") }
    }

    private static func item() async throws -> BackgroundItem {
        guard let program = Bundle.main.executablePath else { throw CommandProblem("This program cannot find itself.") }
        return BackgroundItem(program: program, environment: await .current())
    }
}
