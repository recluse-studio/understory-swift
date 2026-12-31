// Holds one conversation with Claude Code and the questions it is waiting on.
import Foundation
import UnderstoryKit

actor ClaudeSession: AgentSession {
    private enum Waiting {
        case approval(input: JSONValue)
        case questions(QuestionRound, input: JSONValue)
    }

    nonisolated let events: AsyncStream<AgentEvent>
    private let announce: AsyncStream<AgentEvent>.Continuation
    private let process: ChildProcess
    private var translator = ClaudeEvents()
    private var waiting: [String: Waiting] = [:]
    private var requests = 0
    private var isWorking = false
    private var isStopping = false

    init(_ process: ChildProcess) {
        self.process = process
        (events, announce) = AsyncStream.makeStream()
    }

    func open() async throws {
        try await ask("initialize", ["hooks": [:]])
        Task { await listen() }
    }

    func send(_ prompt: AgentPrompt) async throws {
        isWorking = true
        isStopping = false
        try await write(ClaudeWire.message(prompt))
    }

    func answer(_ request: String, with answer: RequestAnswer) async throws {
        let id = String(request.prefix { $0 != "#" })
        switch waiting.removeValue(forKey: id) {
        case .approval(let input):
            let isAllowed = answer.choice == "allow"
            try await write(isAllowed ? ClaudeWire.allow(id, input: input) : ClaudeWire.deny(id, because: answer.text))
        case .questions(var round, let input):
            round.take(answer)
            if let next = round.current {
                waiting[id] = .questions(round, input: input)
                announce.yield(.asked(next))
            } else {
                var fields = input.fields
                fields["answers"] = .object(round.answers.mapValues { .string($0.value) })
                try await write(ClaudeWire.allow(id, input: .object(fields)))
            }
        case nil: break
        }
    }

    func setPermission(_ permission: PermissionChoice) async throws {
        try await ask("set_permission_mode", ["mode": .string(ClaudeWire.mode(permission))])
    }

    func interrupt() async {
        isStopping = true
        try? await ask("interrupt")
    }

    func end() async { await process.end() }

    private func listen() async {
        while let line = await process.nextLine() {
            guard let message = JSONValue(line: line) else { continue }
            switch message["type"].string {
            case "control_request": await take(message)
            case "control_cancel_request":
                guard let id = message["request_id"].string, let lost = waiting.removeValue(forKey: id) else { break }
                if case .questions(let round, _) = lost, let current = round.current {
                    announce.yield(.withdrew(request: current.id))
                } else {
                    announce.yield(.withdrew(request: id))
                }
            default: for event in translator.read(message) { tell(event) }
            }
        }
        await finish()
    }

    private func tell(_ event: AgentEvent) {
        guard case .ended(let ending) = event else {
            announce.yield(event)
            return
        }
        isWorking = false
        waiting = [:]
        announce.yield(.ended(isStopping ? .stopped : ending))
        isStopping = false
    }

    private func take(_ message: JSONValue) async {
        guard let id = message["request_id"].string else { return }
        let request = message["request"]
        guard request["subtype"].string == "can_use_tool", let tool = request["tool_name"].string else {
            let refusal: JSONValue = [
                "subtype": "error", "request_id": .string(id), "error": "Understory cannot do this.",
            ]
            try? await write(["type": "control_response", "response": refusal])
            return
        }
        let input = request["input"]
        let asker = request["agent_id"].string.map { _ in request["agent_type"].string ?? "A helper" }
        if tool == "AskUserQuestion" {
            let round = QuestionRound(
                id: id, questions: input["questions"].list.compactMap(Self.question), asker: asker)
            guard let first = round.current else { return }
            waiting[id] = .questions(round, input: input)
            announce.yield(.asked(first))
        } else {
            waiting[id] = .approval(input: input)
            announce.yield(.asked(Self.approval(id, tool, request, asker: asker)))
        }
    }

    private static func question(_ question: JSONValue) -> QuestionRound.Question? {
        guard let text = question["question"].string else { return nil }
        let choices = question["options"].list.compactMap(\.["label"].string).map {
            PendingRequest.Choice(id: $0, title: $0)
        }
        return .init(key: text, text: text, choices: choices)
    }

    private static func approval(_ id: String, _ tool: String, _ request: JSONValue, asker: String?) -> PendingRequest {
        let input = request["input"]
        if tool == "ExitPlanMode" {
            return PendingRequest(
                id: id, subject: .plan, text: input["plan"].string ?? "",
                choices: .approval("Start work", "Keep planning"),
                acceptsText: true, asker: asker)
        }
        let isEdit = ["Edit", "Write", "NotebookEdit"].contains(tool)
        let text = input["command"].string ?? input["file_path"].string ?? "\(tool) \(input.line)"
        return PendingRequest(
            id: id, subject: isEdit ? .edit : .command, text: text, folder: request["blocked_path"].string,
            choices: .approval(), acceptsText: true, asker: asker)
    }

    private func ask(_ subtype: String, _ fields: [String: JSONValue] = [:]) async throws {
        requests += 1
        try await write(ClaudeWire.request("understory-\(requests)", subtype, fields))
    }

    private func write(_ message: JSONValue) async throws { try await process.write(message.line) }

    /// The program ended. If a turn was running, say why.
    private func finish() async {
        await process.end()
        let (code, errors) = await process.result()
        if isWorking {
            let problem = AgentProblem.ended(
                agent: ClaudeEvents.agentName, reason: errors.isEmpty ? "exit code \(code)" : errors)
            announce.yield(.ended(isStopping ? .stopped : .failed(problem.description)))
        }
        announce.finish()
    }
}

extension [PendingRequest.Choice] {
    static func approval(_ yes: String = "Allow", _ no: String = "Decline") -> Self {
        [.init(id: "allow", title: yes), .init(id: "deny", title: no, allows: false)]
    }
}
