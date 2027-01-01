// Asks Tailscale whether a device belongs to the same person as this computer, so it can connect at once.
import Foundation
import UnderstoryKit

struct TailscaleOwner: Sendable {
    private struct Status: Decodable {
        struct Machine: Decodable {
            let UserID: Int
            let Tags: [String]?
        }
        let `Self`: Machine
    }

    private struct Answer: Decodable {
        struct Machine: Decodable {
            let User: Int
            let Tags: [String]?
        }
        let Node: Machine
    }

    let environment: AgentEnvironment
    private static let macProgram = "/Applications/Tailscale.app/Contents/MacOS/Tailscale"

    /// Both ends must be Tailscale addresses, which only a machine signed in to the same network can use.
    /// A machine with a tag belongs to nobody in particular, so it has to ask.
    func isMine(_ device: String, reached computer: String) async -> Bool {
        guard TailscaleAddress.matches(device), TailscaleAddress.matches(computer),
            let me: Status = await read(["status", "--json", "--peers=false"]),
            let other: Answer = await read(["whois", "--json", device])
        else { return false }
        let hasTag = [me.Self.Tags, other.Node.Tags].contains { $0?.isEmpty == false }
        return !hasTag && me.Self.UserID != 0 && me.Self.UserID == other.Node.User
    }

    private func read<Value: Decodable>(_ arguments: [String]) async -> Value? {
        guard let program = environment.find("tailscale") ?? environment.find(Self.macProgram),
            let process = try? ChildProcess(
                program, arguments, folder: "/",
                // Without this, the Mac app's own program tries to open its window when no terminal started it.
                environment: environment.variables.merging(["TAILSCALE_BE_CLI": "1"]) { $1 })
        else { return nil }
        let clock = Task {
            try await Task.sleep(for: .seconds(5))
            await process.end()
        }
        defer { clock.cancel() }
        await process.closeInput()
        var lines: [String] = []
        while let line = await process.nextLine() { lines.append(line) }
        guard await process.result().code == 0 else { return nil }
        return try? JSONDecoder().decode(Value.self, from: Data(lines.joined(separator: "\n").utf8))
    }
}
