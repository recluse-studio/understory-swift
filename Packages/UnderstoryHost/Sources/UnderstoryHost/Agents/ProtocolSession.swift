// Holds one conversation with an agent that speaks the Agent Client Protocol.
import Foundation
import UnderstoryKit

actor ProtocolSession: AgentSession {
    private enum Waiting {
        case approval(JSONValue, JSONValue)
        case questions(JSONValue, QuestionRound, form: JSONValue)
    }

    nonisolated let events: AsyncStream<AgentEvent>
    private let announce: AsyncStream<AgentEvent>.Continuation
    private let channel: JSONRPCChannel
    private let agent: ProtocolAgent.Description
    private var translator: ProtocolEvents
    private var session = ""
    private var turn: Int?
    private var isStopping = false
    private var waiting: [String: Waiting] = [:]

    init(_ channel: JSONRPCChannel, _ agent: ProtocolAgent.Description) {
        self.channel = channel
        self.agent = agent
        translator = ProtocolEvents(questionTool: agent.questionTool)
        (events, announce) = AsyncStream.makeStream()
    }

    func open(_ start: AgentStart) async throws {
        _ = try await channel.ask("initialize", ProtocolWire.hello)
        var place: [String: JSONValue] = ["cwd": .string(start.folder), "mcpServers": []]
        if let earlier = start.session { place["sessionId"] = .string(earlier) }
        let opened = try await channel.ask(start.session == nil ? "session/new" : "session/resume", .object(place))
        session = opened["sessionId"].string ?? start.session ?? ""
        let options = opened["configOptions"].list
        try await choose(start.choice.model, "model", options)
        try await choose(start.choice.effort, "thought_level", options)
        try await setPermission(start.choice.permission)
        announce.yield(.session(session))
        Task { await listen() }
    }

    func send(_ prompt: AgentPrompt) async throws {
        isStopping = false
        turn = try await channel.post(
            "session/prompt", ["sessionId": .string(session), "prompt": ProtocolWire.prompt(prompt)])
    }

    func answer(_ request: String, with answer: RequestAnswer) async throws {
        let key = String(request.prefix { $0 != "#" })
        switch waiting.removeValue(forKey: key) {
        case .approval(let id, let asked):
            try await channel.reply(to: id, ProtocolWire.option(asked, allows: answer.choice == "allow"))
        case .questions(let id, var round, let form):
            round.take(answer)
            if let next = round.current {
                waiting[key] = .questions(id, round, form: form)
                announce.yield(.asked(next))
            } else {
                try await channel.reply(to: id, ProtocolWire.answers(round, form))
            }
        case nil: break
        }
    }

    /// An agent without modes reads its permission when it starts, so a change waits for the next start.
    func setPermission(_ permission: PermissionChoice) async throws {
        guard let mode = agent.modes[permission] else { return }
        _ = try await channel.ask("session/set_mode", ["sessionId": .string(session), "modeId": .string(mode)])
    }

    func interrupt() async {
        isStopping = true
        try? await channel.tell("session/cancel", ["sessionId": .string(session)])
        for case .approval(let id, _) in waiting.values {
            try? await channel.reply(to: id, ["outcome": ["outcome": "cancelled"]])
        }
        for case .questions(let id, _, _) in waiting.values { try? await channel.reply(to: id, ["action": "cancel"]) }
        waiting = [:]
    }

    func end() async { await channel.end() }

    private func choose(_ value: String?, _ category: String, _ options: [JSONValue]) async throws {
        guard let value, let option = options.first(where: { $0["category"].string == category }) else { return }
        _ = try await channel.ask(
            "session/set_config_option",
            ["sessionId": .string(session), "configId": option["id"], "value": .string(value)])
    }

    private func listen() async {
        for await incoming in channel.incoming {
            switch incoming {
            case .notice("session/update", let notice) where notice["sessionId"].string == session:
                for event in translator.read(notice["update"]) { announce.yield(event) }
            case .notice: break
            case .request(let id, let method, let request): await take(id, method, request)
            case .answer(let id, let result) where id == turn: finishTurn(result)
            case .answer: break
            }
        }
        await finish()
    }

    private func finishTurn(_ result: Result<JSONValue, JSONRPCChannel.Failure>) {
        turn = nil
        waiting = [:]
        let ending: TurnEnding =
            switch result {
            case .failure(let failure): .failed(failure.problem(agent).description)
            case .success(let answer):
                switch answer["stopReason"].string {
                case "end_turn": .finished
                case "cancelled": .stopped
                case "refusal": .failed("\(agent.name) declined to continue.")
                default: .failed("\(agent.name) ran out of room for this turn. Send a message to continue.")
                }
            }
        announce.yield(.ended(isStopping ? .stopped : ending))
        isStopping = false
    }

    private func take(_ id: JSONValue, _ method: String, _ request: JSONValue) async {
        let key = "\(agent.id)-\(id.string ?? id.line)"
        let asker = request["sessionId"].string == session ? nil : "A helper"
        switch method {
        case "session/request_permission":
            let call = request["toolCall"]
            let isEdit = ["edit", "delete", "move"].contains(call["kind"].string)
            waiting[key] = .approval(id, request)
            announce.yield(
                .asked(
                    PendingRequest(
                        id: key, subject: isEdit ? .edit : .command,
                        text: call["rawInput"]["command"].string ?? call["title"].string ?? "Use a tool",
                        folder: call["rawInput"]["cwd"].string, choices: .approval(), asker: asker)))
        case "elicitation/create":
            let round = QuestionRound(id: key, questions: ProtocolWire.questions(request), asker: asker)
            guard let first = round.current else {
                try? await channel.reply(to: id, ["action": "decline"])
                return
            }
            waiting[key] = .questions(id, round, form: request)
            announce.yield(.asked(first))
        default: try? await channel.refuse(id)
        }
    }

    private func finish() async {
        await channel.end()
        let (code, errors) = await channel.result()
        if turn != nil {
            let problem = AgentProblem.ended(agent: agent.name, reason: errors.isEmpty ? "exit code \(code)" : errors)
            announce.yield(.ended(isStopping ? .stopped : .failed(problem.description)))
        }
        announce.finish()
    }
}
