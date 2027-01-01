// An agent that follows a script, for learning, for tests and for App Review. It runs no program.
import Foundation
import UnderstoryKit

public struct PracticeAgent: CodingAgent {
    public static let agentID = "practice"
    public let id = Self.agentID
    public let name = "Practice"
    public let abilities: AgentAbilities
    /// How long each step takes.
    private let pace: Duration

    public init(steers: Bool = false, pace: Duration = .zero) {
        abilities = AgentAbilities(steers: steers, asksQuestions: true)
        self.pace = pace
    }

    public var report: AgentReport { AgentReport(id: id, name: name, abilities: abilities, version: "1") }

    public func begin(_ start: AgentStart) async throws -> any AgentSession {
        PracticeSession(session: start.session ?? "practice-\(UUID())", pace: pace)
    }
}

actor PracticeSession: AgentSession {
    nonisolated let events: AsyncStream<AgentEvent>
    private let announce: AsyncStream<AgentEvent>.Continuation
    private let session: String
    private let pace: Duration
    private var turn: Task<Void, Never>?
    private var waiting: (request: PendingRequest, answer: CheckedContinuation<RequestAnswer?, Never>)?
    private var count = 0

    init(session: String, pace: Duration) {
        self.session = session
        self.pace = pace
        (events, announce) = AsyncStream.makeStream()
    }

    func send(_ prompt: AgentPrompt) {
        guard turn == nil else {
            announce.yield(.reply("\n\nI have your message: \(prompt.text)"))
            return
        }
        announce.yield(.session(session))
        turn = Task { await follow(PracticeScript.script(for: prompt.text)) }
    }

    func answer(_ request: String, with answer: RequestAnswer) {
        guard waiting?.request.id == request else { return }
        waiting?.answer.resume(returning: answer)
        waiting = nil
    }

    func setPermission(_ permission: PermissionChoice) {}

    func interrupt() {
        turn?.cancel()
        waiting?.answer.resume(returning: nil)
        waiting = nil
    }

    func end() {
        interrupt()
        if turn == nil { announce.finish() }
        turn = nil
        announce.finish()
    }

    private func follow(_ script: PracticeScript) async {
        var ending = TurnEnding.finished
        for step in script.steps {
            if pace > .zero { try? await Task.sleep(for: pace) }
            if Task.isCancelled { break }
            if case .fail(let reason) = step {
                ending = .failed(reason)
                break
            }
            guard await take(step) else {
                ending = .finished
                break
            }
        }
        turn = nil
        announce.yield(.ended(Task.isCancelled ? .stopped : ending))
    }

    /// False when the person said no, which ends the script.
    private func take(_ step: PracticeScript.Step) async -> Bool {
        count += 1
        let id = "practice-\(count)"
        switch step {
        case .reply(let text): announce.yield(.reply(text))
        case .step(let title, let detail): announce.yield(.activity(Activity(id: id, title: title, detail: detail)))
        case .failedStep(let title, let detail):
            announce.yield(.activity(Activity(id: id, title: title, detail: detail, isFailure: true)))
        case .command(let command): return await approve(.command, command, id)
        case .edit(let file): return await approve(.edit, file, id)
        case .plan(let plan): return await approve(.plan, plan, id)
        case .question(let text, let choices):
            let options = choices.map { PendingRequest.Choice(id: $0, title: $0) }
            return await ask(
                PendingRequest(id: id, subject: .question, text: text, choices: options, acceptsText: true)) != nil
        case .hold: while !Task.isCancelled { try? await Task.sleep(for: .seconds(3600)) }
        case .fail: return false
        }
        return true
    }

    private func approve(_ subject: PendingRequest.Subject, _ text: String, _ id: String) async -> Bool {
        let choices = [
            PendingRequest.Choice(id: "allow", title: "Allow"), .init(id: "deny", title: "Decline", allows: false),
        ]
        let answer = await ask(
            PendingRequest(id: id, subject: subject, text: text, folder: PracticeWorkspace.folder, choices: choices))
        if answer?.choice == "deny" { announce.yield(.reply("Understood. I have not done that.")) }
        return answer?.choice == "allow"
    }

    private func ask(_ request: PendingRequest) async -> RequestAnswer? {
        await withCheckedContinuation { answer in
            guard !Task.isCancelled else { return answer.resume(returning: nil) }
            waiting = (request, answer)
            announce.yield(.asked(request))
        }
    }
}
