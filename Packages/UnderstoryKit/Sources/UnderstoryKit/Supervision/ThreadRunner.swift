// Runs one thread: keeps its agent, sends messages in order and records what happens.
import Foundation

actor ThreadRunner {
    private let id: ThreadID
    private let log: ThreadLog
    private let workspace: any ThreadWorkspace
    private let findAgent: @Sendable (String) async -> (any CodingAgent)?
    private let now: @Sendable () -> Date

    private var session: (any AgentSession)?
    /// What the session began with. A new model or effort needs a new session.
    private var sessionChoice: AgentChoice?
    private var steers = false
    private var isBusy = false
    private var isStopping = false
    private var isFinishing = false
    private var filesBefore: String?
    private var sendNext: ThreadMessage?
    private var joiner = ReplyJoiner()
    private var flush: Task<Void, Never>?
    private var answering: Set<String> = []
    private(set) var commands: [String] = []

    init(
        _ id: ThreadID, log: ThreadLog, workspace: any ThreadWorkspace, now: @escaping @Sendable () -> Date,
        findAgent: @escaping @Sendable (String) async -> (any CodingAgent)?
    ) {
        self.id = id
        self.log = log
        self.workspace = workspace
        self.now = now
        self.findAgent = findAgent
    }

    // MARK: What a person does

    /// Sends the message, or queues it behind the turn that is running.
    func send(_ message: ThreadMessage) async throws {
        guard isBusy else {
            isBusy = true
            let queue = await log.thread(id)?.queue.filter { $0.id != message.id } ?? []
            guard let first = queue.first else {
                try await record(.unqueued(message.id), if: await isQueued(message.id))
                return try await beginTurn(message)
            }
            try await record(.queued(message))
            try await record(.unqueued(first.id))
            return try await beginTurn(first)
        }
        try await record(.queued(message))
        // The turn may have ended while this was being saved.
        guard !isBusy, let first = await log.thread(id)?.queue.first, !isBusy else { return }
        isBusy = true
        try await record(.unqueued(first.id))
        try await beginTurn(first)
    }

    /// Steers the turn if the agent can. Otherwise stops it and sends this next.
    func sendNow(_ message: ThreadMessage) async throws {
        try await record(.unqueued(message.id), if: await isQueued(message.id))
        guard isBusy else {
            isBusy = true
            return try await beginTurn(message)
        }
        guard steers, let session else {
            sendNext = message
            return await stop()
        }
        try await record(.sent(message))
        try await session.send(prompt(message))
    }

    func answer(_ request: String, with answer: RequestAnswer) async throws {
        guard answering.insert(request).inserted,
            let open = await log.thread(id)?.requests.first(where: { $0.id == request })
        else { throw SupervisorProblem.alreadyAnswered }
        guard open.accepts(answer) else {
            answering.remove(request)
            throw SupervisorProblem.wrongAnswer
        }
        try await record(.answered(request: request, answer))
        try await session?.answer(request, with: answer)
    }

    func stop() async {
        guard isBusy, !isStopping else { return }
        isStopping = true
        guard let session else { return }
        await session.interrupt()
        // An agent that does not stop when asked is ended.
        Task {
            try? await Task.sleep(for: .seconds(5))
            if isStopping { await session.end() }
        }
    }

    func choose(_ choice: AgentChoice) async throws {
        try await record(.chose(choice))
        if isBusy, choice.permission != sessionChoice?.permission {
            try await session?.setPermission(choice.permission)
        }
    }

    func undo() async throws {
        guard !isBusy else { throw SupervisorProblem.stillWorking }
        guard let state = await log.thread(id), let saved = state.savedTurn else {
            throw SupervisorProblem.nothingToUndo
        }
        isBusy = true
        defer { isBusy = false }
        _ = try await workspace.undo(saved, in: state.folder)
        try await record(.turnUndone(turn: saved.turn))
    }

    func end() async {
        isStopping = true
        await session?.end()
        session = nil
    }

    // MARK: A turn

    private func beginTurn(_ message: ThreadMessage) async throws {
        isStopping = false
        try await record(.sent(message))
        guard let state = await log.thread(id) else { return }
        let turn = state.turn + 1
        try await record(.turnStarted(turn: turn))
        do {
            filesBefore = try await workspace.save(id, in: state.folder, turn: turn, .before)
            let session = try await readySession(state)
            guard !isStopping else { return await finishTurn(.stopped) }
            try await session.send(prompt(message))
        } catch {
            await finishTurn(isStopping ? .stopped : .failed(String(describing: error)))
        }
    }

    private func readySession(_ state: ThreadState) async throws -> any AgentSession {
        if let session, sessionChoice == state.choice { return session }
        await session?.end()
        session = nil
        guard let agent = await findAgent(state.choice.agent) else {
            throw SupervisorProblem.unknownAgent(state.choice.agent)
        }
        guard agent.abilities.permissions.contains(state.choice.permission) else {
            throw SupervisorProblem.permissionNotOffered(agent: agent.name, state.choice.permission.title)
        }
        // Another agent's conversation cannot be resumed.
        let resumes = sessionChoice == nil || sessionChoice?.agent == state.choice.agent
        let start = AgentStart(folder: state.folder, choice: state.choice, session: resumes ? state.session : nil)
        let session = try await agent.begin(start)
        self.session = session
        sessionChoice = state.choice
        steers = agent.abilities.steers
        Task { await listen(to: session) }
        return session
    }

    private func listen(to session: any AgentSession) async {
        for await event in session.events {
            do { try await take(event) } catch {
                // The history cannot be written, so nothing more should happen unrecorded.
                await session.end()
            }
        }
        guard let current = self.session,
            ObjectIdentifier(current as AnyObject) == ObjectIdentifier(session as AnyObject)
        else { return }
        self.session = nil
        if isBusy {
            await finishTurn(
                isStopping ? .stopped : .failed("The agent stopped unexpectedly. Send a message to go on."))
        }
    }

    private func take(_ event: AgentEvent) async throws {
        if case .reply(let text) = event { return try await join(text) }
        if case .commands(let names) = event { return commands = names }
        try await saveReply()
        switch event {
        case .reply, .commands: break
        case .session(let name): try await record(.sessionNamed(name), if: await log.thread(id)?.session != name)
        case .permission(let real):
            guard var choice = await log.thread(id)?.choice, choice.permission != real else { return }
            choice.permission = real
            sessionChoice = choice
            try await record(.chose(choice))
        case .activity(let activity): try await record(.activity(activity))
        case .asked(let request): try await record(.asked(request))
        case .withdrew(let request): try await record(.answered(request: request, RequestAnswer()))
        case .ended(let ending): await finishTurn(ending)
        }
    }

    private func finishTurn(_ ending: TurnEnding) async {
        guard isBusy, !isFinishing else { return }
        isFinishing = true
        try? await saveReply()
        if let state = await log.thread(id), let before = filesBefore,
            let after = try? await workspace.save(id, in: state.folder, turn: state.turn, .after), after != before
        {
            try? await record(.turnSaved(turn: state.turn, before: before, after: after))
        }
        filesBefore = nil
        answering = []
        try? await record(.turnEnded(ending))
        (isStopping, isFinishing) = (false, false)
        let queued = ending == .finished ? await log.thread(id)?.queue.first : nil
        guard let next = sendNext ?? queued else {
            isBusy = false
            return
        }
        if sendNext == nil { try? await record(.unqueued(next.id)) }
        sendNext = nil
        do { try await beginTurn(next) } catch { isBusy = false }
    }

    // MARK: Replies

    private func join(_ text: String) async throws {
        if let ready = joiner.add(text, at: Date()) {
            flush?.cancel()
            flush = nil
            return try await record(.reply(ready))
        }
        guard flush == nil else { return }
        flush = Task {
            try? await Task.sleep(for: .seconds(ReplyJoiner.interval))
            if !Task.isCancelled { try? await saveReply() }
        }
    }

    private func saveReply() async throws {
        flush?.cancel()
        flush = nil
        if let rest = joiner.flush() { try await record(.reply(rest)) }
    }

    // MARK: Small things

    private func isQueued(_ message: UUID) async -> Bool {
        await log.thread(id)?.queue.contains { $0.id == message } ?? false
    }

    private func prompt(_ message: ThreadMessage) throws -> AgentPrompt {
        AgentPrompt(text: message.text, images: try message.images.map(workspace.image))
    }

    private func record(_ kind: ThreadEvent.Kind, if isNeeded: Bool = true) async throws {
        if isNeeded { try await log.append(kind, to: id, at: now()) }
    }
}
