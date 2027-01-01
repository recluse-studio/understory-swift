// Runs a pretend host that plays scripted scenes for automatic tests.
import Foundation
import UnderstoryKit

public struct PracticeHost: Sendable {
    private struct NotStarted: Error {}

    public let supervisor: ThreadSupervisor
    public let clock: HeldClock
    private static let project = Project(folder: PracticeWorkspace.folder, name: "Harbour")

    /// Starts a pretend host in a temporary folder.
    public init(
        folder: URL, pace: Duration = .zero, clock: HeldClock = HeldClock(),
        settingsChanged: @escaping @Sendable (HostSettings) async -> Void = { _ in }
    ) async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let list = folder.appending(path: "projects.json")
        try JSONEncoder.history.encode([Self.project]).write(to: list)
        let agent = PracticeAgent(pace: pace)
        self.clock = clock
        supervisor = try await ThreadSupervisor(
            .init(
                folder: folder, workspace: PracticeWorkspace(), agents: { $0 == agent.id ? agent : nil },
                reports: { [agent.report] }, now: { clock.now }), settingsChanged: settingsChanged)
        var settings = HostSettings()
        settings.newThread = AgentChoice(agent: agent.id)
        try await supervisor.settings.save(settings)
    }

    /// Plays a scene up to the moment it shows, with the clock back at 09:41.
    @discardableResult
    public func play(_ scene: PracticeScene) async throws -> [ThreadID] {
        var ids: [ThreadID] = []
        for (message, minutes) in scene.threads {
            clock.move(minutes: -minutes)
            let id = try await start(message)
            ids.append(id)
            clock.move(minutes: minutes)
            if message.hasPrefix("Check the spelling") { _ = await supervisor.perform(.settle(id, true)) }
        }
        return ids
    }

    /// Starts a thread and waits until it asks, ends or holds.
    public func start(_ message: String) async throws -> ThreadID {
        let new = NewThread(
            project: Self.project.id, message: ThreadMessage(text: message),
            choice: AgentChoice(agent: PracticeAgent.agentID), usesWorktree: true)
        guard case .started(let id) = await supervisor.perform(.start(new)) else { throw NotStarted() }
        let holds = PracticeScript.script(for: message).steps
        while let state = await supervisor.state(of: id) {
            let isSettled = state.turn > 0 && (!state.isWorking || !state.requests.isEmpty)
            let hasReachedHold = holds.last == .hold && state.items.count >= holds.count
            if isSettled || hasReachedHold { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        return id
    }
}
