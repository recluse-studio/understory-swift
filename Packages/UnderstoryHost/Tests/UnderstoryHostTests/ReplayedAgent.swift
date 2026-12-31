// Runs a recorded agent session for a test and keeps what the agent was told.
import Foundation
import UnderstoryKit

@testable import UnderstoryHost

struct ReplayedAgent {
    let folder: URL
    let environment: AgentEnvironment
    let program: String
    private let heardFile: URL

    init(_ recording: String, hangs: Bool = false) throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "replay-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        heardFile = folder.appending(path: "heard.jsonl")
        let recordings = Bundle.module.bundleURL.appending(path: "Recordings")
        let inResources = Bundle.module.resourceURL?.appending(path: "Recordings") ?? recordings
        var variables = ProcessInfo.processInfo.environment
        variables["REPLAY_RECORDING"] = inResources.appending(path: "\(recording).txt").path(percentEncoded: false)
        variables["REPLAY_HEARD"] = heardFile.path(percentEncoded: false)
        variables["REPLAY_HANGS"] = hangs ? "yes" : nil
        environment = AgentEnvironment(variables)
        program = try Self.findProgram()
    }

    /// The stand-in is built beside the tests, a few folders up from their resources.
    private static func findProgram() throws -> String {
        var place = Bundle.module.bundleURL
        for _ in 0..<6 {
            place.deleteLastPathComponent()
            let path = place.appending(path: "AgentReplay").path(percentEncoded: false)
            if FileManager.default.isExecutableFile(atPath: path) { return path }
        }
        throw CocoaError(.fileNoSuchFile)
    }

    func remove() { try? FileManager.default.removeItem(at: folder) }

    var heard: [JSONValue] {
        ((try? String(contentsOf: heardFile, encoding: .utf8)) ?? "").split(separator: "\n")
            .compactMap { JSONValue(line: String($0)) }
    }

    func start(_ permission: PermissionChoice = .ask) -> AgentStart {
        AgentStart(
            folder: folder.path(percentEncoded: false), choice: AgentChoice(agent: "test", permission: permission))
    }
}

/// Plays a person: allows everything and picks the last choice of a question.
func tell(_ story: AsyncStream<AgentEvent>, to session: any AgentSession) async throws -> [AgentEvent] {
    var seen: [AgentEvent] = []
    for await event in story {
        if case .reply(let more) = event, case .reply(let earlier)? = seen.last {
            seen[seen.count - 1] = .reply(earlier + more)
        } else {
            seen.append(event)
        }
        if case .asked(let request) = event {
            let choice = request.subject == .question ? request.choices.last : request.choices.first
            try await session.answer(request.id, with: RequestAnswer(choice: choice?.id))
        }
        if case .ended = event { break }
    }
    return seen
}
