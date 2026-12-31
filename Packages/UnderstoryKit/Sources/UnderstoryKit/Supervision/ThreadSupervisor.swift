// Owns every running thread on a host and is the only one that writes their history.
import Foundation

public actor ThreadSupervisor: ThreadService {
    /// Where and with what a supervisor works.
    public struct Parts: Sendable {
        let folder: URL
        let workspace: any ThreadWorkspace
        let agents: @Sendable (String) async -> (any CodingAgent)?
        let reports: @Sendable () async -> [AgentReport]
        let now: @Sendable () -> Date

        public init(
            folder: URL, workspace: any ThreadWorkspace,
            agents: @escaping @Sendable (String) async -> (any CodingAgent)?,
            reports: @escaping @Sendable () async -> [AgentReport] = { [] },
            now: @escaping @Sendable () -> Date = { Date() }
        ) {
            self.folder = folder
            self.workspace = workspace
            self.agents = agents
            self.reports = reports
            self.now = now
        }
    }

    public static let interrupted = "Understory closed while this was running. Send a message to go on."

    private let parts: Parts
    private let log: ThreadLog
    private let projects: ProjectList
    public nonisolated let settings: SettingsStore
    private let fan = UpdateFan()
    private var runners: [ThreadID: ThreadRunner] = [:]
    private var settling: Task<Void, Never>?

    public init(_ parts: Parts, settingsChanged: @escaping @Sendable (HostSettings) async -> Void = { _ in })
        async throws
    {
        self.parts = parts
        let fan = fan
        log = try ThreadLog(folder: parts.folder.appending(path: "threads")) { fan.send($0, $1) }
        projects = try ProjectList(file: parts.folder.appending(path: "projects.json"))
        settings = try SettingsStore(file: parts.folder.appending(path: "settings.json"), changed: settingsChanged)
        for thread in await log.threads where thread.isWorking {
            try await log.append(.turnEnded(.failed(Self.interrupted)), to: thread.id, at: parts.now())
        }
        settling = Task { [weak self] in
            while !Task.isCancelled {
                await self?.settleQuietThreads()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    // MARK: ThreadService

    public func overview() async -> (threads: [ThreadSummary], projects: [Project]) {
        (await log.threads.map(ThreadSummary.init), await projects.projects)
    }

    public func events(of thread: ThreadID, after sequence: Int) async throws -> [ThreadEvent] {
        try await log.events(of: thread, after: sequence)
    }

    public func updates() -> AsyncStream<ServiceUpdate> { fan.listen() }

    public func perform(_ request: HostRequest) async -> HostReply {
        do { return try await carryOut(request) } catch { return .failed(String(describing: error)) }
    }

    public func state(of thread: ThreadID) async -> ThreadState? { await log.thread(thread) }

    /// Ends every agent, such as when the host stops.
    public func stop() async {
        settling?.cancel()
        for runner in runners.values { await runner.end() }
        for thread in await log.threads where thread.isWorking {
            _ = try? await log.append(.turnEnded(.failed(Self.interrupted)), to: thread.id, at: parts.now())
        }
        runners = [:]
    }

    // MARK: Requests

    private func carryOut(_ request: HostRequest) async throws -> HostReply {
        switch request {
        case .start(let new): return .started(try await start(new))
        case .send(let id, let message, let isNow):
            let runner = try await runner(id)
            if isNow { try await runner.sendNow(message) } else { try await runner.send(message) }
        case .unqueue(let id, let message): try await log.append(.unqueued(message), to: id, at: parts.now())
        case .answer(let id, let request, let answer): try await runner(id).answer(request, with: answer)
        case .stop(let id): try await runner(id).stop()
        case .choose(let id, let choice): try await runner(id).choose(choice)
        case .settle(let id, let isSettled): try await log.append(.settled(isSettled), to: id, at: parts.now())
        case .pin(let id, let isPinned): try await log.append(.pinned(isPinned), to: id, at: parts.now())
        case .rename(let id, let title):
            try await log.append(.renamed(ThreadTitle.title(for: title)), to: id, at: parts.now())
        case .delete(let id): return try await delete(id)
        case .undoTurn(let id): try await runner(id).undo()
        case .addProject(let folder): return try await addProject(folder)
        case .removeProject(let id):
            try await projects.remove(id)
            fan.send(.projects(await projects.projects))
        case .readSettings: return .settings(await settings.settings)
        case .saveSettings(let new): try await settings.save(new)
        case .readAgents: return .agents(await parts.reports())
        case .readDevices, .revoke, .makePairingCode: return .failed("This computer does not pair with devices.")
        default: return try await read(request)
        }
        return .done
    }

    private func read(_ request: HostRequest) async throws -> HostReply {
        let workspace = parts.workspace
        switch request {
        case .readChanges(let id, let range): return .changes(try await workspace.changes(in: thread(id), range))
        case .readLines(let id, let range, let path, let ignoringSpace):
            return .lines(try await workspace.lines(of: path, in: thread(id), range, ignoringSpace: ignoringSpace))
        case .readFile(let id, let path): return .file(try await workspace.read(path, in: thread(id).folder))
        case .findFiles(let id, let letters): return .names(try await workspace.find(letters, in: thread(id).folder))
        case .readCommands(let id): return .names(try await runner(id).commands)
        case .addImage(let data, let ending): return .names([try await workspace.addImage(data, ending: ending)])
        case .readImage(let name): return .file(try Data(contentsOf: workspace.image(name)))
        default: return .failed("This computer runs an older Understory. Update it.")
        }
    }

    private func start(_ new: NewThread) async throws -> ThreadID {
        let id = ThreadID()
        let title = ThreadTitle.title(for: new.message.text)
        let place = try await parts.workspace.open(new.project, for: id, titled: title, usesWorktree: new.usesWorktree)
        let opening = ThreadOpening(
            title: title, project: new.project, folder: place.folder, branch: place.branch, choice: new.choice)
        try await log.append(.created(opening), to: id, at: parts.now())
        let runner = try await runner(id)
        Task {
            do {
                if place.branch != nil, let said = try await parts.workspace.setUp(place.folder) {
                    try await log.append(
                        .activity(Activity(id: "setup", title: "Ran this project's setup", detail: said)), to: id,
                        at: parts.now())
                }
                try await runner.send(new.message)
            } catch {
                // Keep the message, so nothing typed is lost.
                _ = try? await log.append(.queued(new.message), to: id, at: parts.now())
                _ = try? await log.append(.turnEnded(.failed(String(describing: error))), to: id, at: parts.now())
            }
        }
        return id
    }

    private func delete(_ id: ThreadID) async throws -> HostReply {
        let state = try await thread(id)
        await runners.removeValue(forKey: id)?.end()
        let note = await parts.workspace.close(state)
        try await log.append(.deleted, to: id, at: parts.now())
        return note.map { .note($0) } ?? .done
    }

    private func addProject(_ folder: String) async throws -> HostReply {
        let path = (folder as NSString).expandingTildeInPath
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue else {
            return .failed("There is no folder at \(folder) on this computer.")
        }
        try await projects.add(Project(folder: URL(filePath: path).standardizedFileURL.path(percentEncoded: false)))
        fan.send(.projects(await projects.projects))
        return .done
    }

    private func settleQuietThreads() async {
        let hours = await settings.settings.settleAfterHours
        for thread in await log.threads where SettleRule.isDue(thread, hours: hours, at: parts.now()) {
            _ = try? await log.append(.settled(true), to: thread.id, at: parts.now())
        }
    }

    private func thread(_ id: ThreadID) async throws -> ThreadState {
        guard let state = await log.thread(id) else { throw SupervisorProblem.noThread }
        return state
    }

    private func runner(_ id: ThreadID) async throws -> ThreadRunner {
        _ = try await thread(id)
        if let runner = runners[id] { return runner }
        let runner = ThreadRunner(id, log: log, workspace: parts.workspace, now: parts.now, findAgent: parts.agents)
        runners[id] = runner
        return runner
    }
}
