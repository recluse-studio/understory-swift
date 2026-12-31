// Plays the practice lesson from start to finish, so each finished build can prove that it works.
import Foundation

/// What a build says after its check. The same lesson gives the same entries everywhere.
public struct PracticeReport: Codable, Sendable, Equatable {
    public var platform: String
    public var system: String
    public var isFinished = false
    public var entries: [String] = []
    public var problem: String?
    /// Whether this device could keep a paired computer and read it back. Nil where it keeps none.
    public var keepsComputers: Bool?

    public init() {
        #if os(macOS)
            platform = "Mac"
        #elseif os(iOS)
            platform = "iPhone or iPad"
        #else
            platform = "Linux"
        #endif
        system = ProcessInfo.processInfo.operatingSystemVersionString
    }
}

public enum PracticeCheck {
    public static let message = "Show me how this works"

    private enum Problem: String, Error {
        case tooSlow = "The lesson did not finish in time."
        case ended = "The connection ended before the lesson did."
        case notStarted = "The lesson could not be started."
    }

    /// Runs the lesson over a connection nothing else uses, and closes it.
    public static func run(over connection: HostConnection, within limit: Duration = .seconds(60)) async
        -> PracticeReport
    {
        var report = PracticeReport()
        do {
            report.entries = try await withThrowingTaskGroup(of: [String].self) { group in
                group.addTask { try await play(over: connection) }
                group.addTask {
                    try await Task.sleep(for: limit)
                    throw Problem.tooSlow
                }
                defer { group.cancelAll() }
                return try await group.next() ?? []
            }
            report.isFinished = true
        } catch {
            report.problem = (error as? Problem)?.rawValue ?? "\(error)"
        }
        await connection.stop()
        return report
    }

    private static func play(over connection: HostConnection) async throws -> [String] {
        await connection.start()
        var thread: ThreadID?
        var state: ThreadState?
        var answered: Set<String> = []
        for await update in connection.updates {
            switch update {
            case .status(.refused(let reason)): throw ConnectionProblem(reason: reason)
            case .message(.overview(_, let projects)) where thread == nil:
                guard let project = projects.first else { throw Problem.notStarted }
                let new = NewThread(
                    project: project.id, message: ThreadMessage(text: message),
                    choice: AgentChoice(agent: PracticeAgent.agentID), usesWorktree: true)
                guard case .started(let id) = try await connection.ask(.start(new)) else { throw Problem.notStarted }
                thread = id
                await connection.follow(id, after: 0)
            case .message(.events(let events)):
                for event in events where event.thread == thread {
                    if state?.apply(event) == nil { state = ThreadState(event) }
                }
                guard let id = thread, let now = state else { continue }
                for request in now.requests where answered.insert(request.id).inserted {
                    _ = try await connection.ask(
                        .answer(id, request: request.id, RequestAnswer(choice: request.choices.first?.id)))
                }
                if now.turn > 0, !now.isWorking, !answered.isEmpty { return now.items.map(words) }
            default: break
            }
        }
        throw Problem.ended
    }

    private static func words(_ item: ThreadItem) -> String {
        switch item.content {
        case .message(let message): "You: \(message.text)"
        case .reply(let text): "Agent: \(text)"
        case .activity(let activity): "Step: \(activity.title)"
        case .request(let request, let answer): "Asked: \(request.text) Answered: \(answer?.choice ?? "nothing")"
        case .ending(let ending): "Ended: \(ending)"
        case .undone: "Undone"
        }
    }
}

private struct ConnectionProblem: Error, CustomStringConvertible {
    let reason: String
    var description: String { reason }
}
