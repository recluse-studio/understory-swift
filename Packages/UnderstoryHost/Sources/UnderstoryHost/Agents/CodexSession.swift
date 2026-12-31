// Holds one conversation with Codex and the requests it is waiting on.
import Foundation
import UnderstoryKit

actor CodexSession: AgentSession {
    private enum Waiting {
        case approval(JSONValue)
        case permissions(JSONValue, asked: JSONValue)
        case questions(JSONValue, QuestionRound)

        var id: JSONValue {
            switch self {
            case .approval(let id), .permissions(let id, _), .questions(let id, _): id
            }
        }
    }

    nonisolated let events: AsyncStream<AgentEvent>
    private let announce: AsyncStream<AgentEvent>.Continuation
    private let channel: JSONRPCChannel
    private var choice: AgentChoice
    private var translator = CodexEvents()
    private var thread = ""
    private var turn: String?
    private var isWorking = false
    private var isStopping = false
    private var waiting: [String: Waiting] = [:]

    init(_ channel: JSONRPCChannel, choice: AgentChoice) {
        self.channel = channel
        self.choice = choice
        (events, announce) = AsyncStream.makeStream()
    }

    func open(_ start: AgentStart) async throws {
        _ = try await channel.ask("initialize", CodexWire.hello)
        try await channel.tell("initialized")
        let method = start.session == nil ? "thread/start" : "thread/resume"
        let opened = try await channel.ask(method, CodexWire.thread(start))
        thread = opened["thread"]["id"].string ?? ""
        announce.yield(.session(thread))
        Task { await listen() }
    }

    func send(_ prompt: AgentPrompt) async throws {
        if let turn {
            let steer: JSONValue = [
                "threadId": .string(thread), "expectedTurnId": .string(turn), "input": CodexWire.input(prompt),
            ]
            _ = try await channel.ask("turn/steer", steer)
            return
        }
        isWorking = true
        isStopping = false
        do {
            let started = try await channel.ask("turn/start", CodexWire.turn(prompt, thread: thread, choice: choice))
            if isWorking { turn = started["turn"]["id"].string }
        } catch {
            isWorking = false
            throw error
        }
    }

    func answer(_ request: String, with answer: RequestAnswer) async throws {
        let key = String(request.prefix { $0 != "#" })
        switch waiting.removeValue(forKey: key) {
        case .approval(let id):
            try await channel.reply(to: id, ["decision": answer.choice == "allow" ? "accept" : "decline"])
        case .permissions(let id, let asked):
            try await channel.reply(to: id, ["permissions": answer.choice == "allow" ? asked : [:], "scope": "turn"])
        case .questions(let id, var round):
            round.take(answer)
            if let next = round.current {
                waiting[key] = .questions(id, round)
                announce.yield(.asked(next))
            } else {
                let answers = round.answers.mapValues { ["answers": [.string($0.value)]] as JSONValue }
                try await channel.reply(to: id, ["answers": .object(answers)])
            }
        case nil: break
        }
    }

    /// Codex takes a new permission with the next turn.
    func setPermission(_ permission: PermissionChoice) { choice.permission = permission }

    func interrupt() async {
        isStopping = true
        guard let turn else { return }
        _ = try? await channel.ask("turn/interrupt", ["threadId": .string(thread), "turnId": .string(turn)])
    }

    func end() async { await channel.end() }

    private func listen() async {
        for await incoming in channel.incoming {
            switch incoming {
            case .notice("serverRequest/resolved", let notice):
                let resolved = waiting.first { $0.value.id == notice["requestId"] }
                if let key = resolved?.key { withdraw(key) }
            case .notice(let method, let notice): hear(method, notice)
            case .request(let id, let method, let request): await take(id, method, request)
            case .answer: break
            }
        }
        await finish()
    }

    private func hear(_ method: String, _ notice: JSONValue) {
        // A helper's own thread stays out of this one. Its requests are shown.
        if let other = notice["threadId"].string, other != thread { return }
        if method == "turn/started" { turn = notice["turn"]["id"].string }
        for event in translator.read(method, notice) {
            if case .ended = event {
                turn = nil
                isWorking = false
                waiting = [:]
            }
            announce.yield(event)
        }
    }

    private func withdraw(_ key: String) {
        guard case .questions(_, let round)? = waiting.removeValue(forKey: key), let current = round.current else {
            announce.yield(.withdrew(request: key))
            return
        }
        announce.yield(.withdrew(request: current.id))
    }

    private func take(_ id: JSONValue, _ method: String, _ request: JSONValue) async {
        let key = "codex-\(id.line)"
        let asker = request["threadId"].string == thread ? nil : "A helper"
        let item = request["itemId"].string ?? ""
        let folder = request["cwd"].string
        var pending: PendingRequest
        switch method {
        case "item/commandExecution/requestApproval":
            let command =
                request["command"].string.map(CodexWire.plain) ?? request["reason"].string ?? "Use the network"
            pending = PendingRequest(
                id: key, subject: .command, text: command, folder: folder, choices: .approval(), asker: asker)
            waiting[key] = .approval(id)
        case "item/fileChange/requestApproval":
            let files = translator.edits[item] ?? request["reason"].string ?? "Files in this project"
            pending = PendingRequest(id: key, subject: .edit, text: files, choices: .approval(), asker: asker)
            waiting[key] = .approval(id)
        case "item/permissions/requestApproval":
            let reason = request["reason"].string ?? request["permissions"].line
            pending = PendingRequest(
                id: key, subject: .command, text: reason, folder: folder, choices: .approval(), asker: asker)
            waiting[key] = .permissions(id, asked: request["permissions"])
        case "item/tool/requestUserInput":
            let round = QuestionRound(
                id: key, questions: request["questions"].list.compactMap(Self.question), asker: asker)
            guard let first = round.current else { return }
            pending = first
            waiting[key] = .questions(id, round)
        default:
            try? await channel.refuse(id)
            return
        }
        announce.yield(.asked(pending))
    }

    private static func question(_ question: JSONValue) -> QuestionRound.Question? {
        guard let key = question["id"].string, let text = question["question"].string else { return nil }
        let choices = question["options"].list.compactMap(\.["label"].string).map {
            PendingRequest.Choice(id: $0, title: $0)
        }
        return .init(key: key, text: text, choices: choices, acceptsText: question["isOther"].isTrue)
    }

    private func finish() async {
        await channel.end()
        let (code, errors) = await channel.result()
        if isWorking {
            let problem = AgentProblem.ended(
                agent: CodexEvents.agentName, reason: errors.isEmpty ? "exit code \(code)" : errors)
            announce.yield(.ended(isStopping ? .stopped : .failed(problem.description)))
        }
        announce.finish()
    }
}
