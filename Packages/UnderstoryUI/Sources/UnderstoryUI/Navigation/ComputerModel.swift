// Holds what this device knows about one computer, kept current by its connection.
import Foundation
import Observation
import UnderstoryKit

@Observable
public final class ComputerModel: Identifiable {
    public typealias Opener = @Sendable (PairedComputer) async throws -> any FrameChannel

    public let id: UUID
    /// True for the computer this app runs on, whose folders and files it can open directly.
    public let isThisComputer: Bool
    public private(set) var name: String
    public private(set) var status = HostConnection.Status.connecting
    public private(set) var threads: [ThreadSummary] = []
    public private(set) var projects: [Project] = []
    public private(set) var states: [ThreadID: ThreadState] = [:]
    public private(set) var agents: [AgentReport] = []
    public private(set) var settings = HostSettings()
    /// Whether it has said which threads it has, since this app opened.
    public private(set) var hasAnswered = false
    /// New devices waiting to be let in, on the computer itself.
    public private(set) var asking: [AskingDevice] = []
    /// The host's own ID, once it has answered.
    private(set) var hostID: String?
    /// What went wrong with the last request, until it is dismissed.
    public var problem: String?

    @ObservationIgnored private let connection: HostConnection
    @ObservationIgnored private var listening: Task<Void, Never>?
    @ObservationIgnored private var viewers: [ThreadID: Int] = [:]
    @ObservationIgnored var onPaired: (PairedComputer) -> Void = { _ in }
    @ObservationIgnored var onAsking: (AskingDevice) -> Void = { _ in }
    @ObservationIgnored var onSummary: (ThreadSummary) -> Void = { _ in }
    @ObservationIgnored var onOverview: ([ThreadSummary]) -> Void = { _ in }

    /// `locate` looks for the computer again before each try, for one whose port changes.
    public init(
        _ computer: PairedComputer, isThisComputer: Bool = false,
        open: @escaping Opener = NetworkChannel.open,
        locate: (@Sendable () async throws -> PairedComputer)? = nil
    ) {
        id = computer.id
        name = computer.name
        self.isThisComputer = isThisComputer
        connection = HostConnection(
            computer, deviceName: isThisComputer ? nil : ThisDevice.name, locate: locate, open: open)
    }

    public var isConnected: Bool { if case .connected = status { true } else { false } }

    var isRefused: Bool { if case .refused = status { true } else { false } }

    public func start() {
        guard listening == nil else { return }
        listening = Task { [weak self, connection] in
            await connection.start()
            for await update in connection.updates { self?.take(update) }
        }
    }

    public func stop() {
        listening?.cancel()
        Task { [connection] in await connection.stop() }
    }

    public func reconnect() { Task { await connection.reconnect() } }

    func moved(to host: FoundHost) { Task { await connection.moved(to: host.addresses, port: host.port) } }

    /// What the button does when this computer cannot be used.
    func tryAgain() {
        guard case .refused(let refusal) = status, refusal.needsNewPairing else { return reconnect() }
        Task { await connection.askAgain() }
    }

    /// Reads a thread for as long as a view shows it.
    func follow(_ thread: ThreadID) {
        viewers[thread, default: 0] += 1
        guard viewers[thread] == 1 else { return }
        let last = states[thread]?.lastSequence ?? 0
        Task { await connection.follow(thread, after: last) }
    }

    func unfollow(_ thread: ThreadID) {
        viewers[thread, default: 1] -= 1
        guard viewers[thread] == 0 else { return }
        viewers[thread] = nil
        Task { await connection.unfollow(thread) }
    }

    /// Asks the computer for something. Nil means it could not, and `problem` says why.
    @discardableResult
    func ask(_ request: HostRequest) async -> HostReply? {
        do {
            let reply = try await connection.ask(request)
            switch reply {
            case .failed(let reason):
                problem = reason
                return nil
            case .note(let note): problem = note
            default: break
            }
            return reply
        } catch {
            problem = "\(name) cannot be reached, so that was not done. Try again when it is back."
            return nil
        }
    }

    /// Does something whose result will show by itself.
    func tell(_ request: HostRequest) { Task { await ask(request) } }

    // These read the thread as it is now, since a shortcut can outlive the view it was drawn with.
    func toggleSettled(_ id: ThreadID) { if let thread = states[id] { tell(.settle(id, !thread.isSettled)) } }
    func togglePin(_ id: ThreadID) { if let thread = states[id] { tell(.pin(id, !thread.isPinned)) } }

    func readAgents() async { if case .agents(let agents)? = await ask(.readAgents) { self.agents = agents } }

    func save(_ settings: HostSettings) async {
        if await ask(.saveSettings(settings)) != nil { self.settings = settings }
    }

    private func take(_ update: HostConnection.Update) {
        switch update {
        case .status(let status):
            if self.status != status { self.status = status }
            guard case .connected(let identity) = status else { return asking = [] }
            hostID = identity.id.uuidString
            name = identity.name
            Task {
                if case .settings(let settings)? = await ask(.readSettings) { self.settings = settings }
                await readAgents()
            }
        case .paired(let computer): onPaired(computer)
        case .message(let message): take(message)
        }
    }

    private func take(_ message: HostMessage) {
        switch message {
        case .overview(let threads, let projects):
            (self.threads, self.projects) = (threads, projects)
            hasAnswered = true
            onOverview(threads)
        case .summary(let summary):
            if let index = threads.firstIndex(where: { $0.id == summary.id }) {
                threads[index] = summary
            } else {
                threads.append(summary)
            }
            onSummary(summary)
        case .removed(let thread):
            threads.removeAll { $0.id == thread }
            states[thread] = nil
        case .events(let events):
            for event in events {
                if states[event.thread]?.apply(event) == nil { states[event.thread] = ThreadState(event) }
            }
        case .asking(let devices):
            for device in devices where !asking.contains(device) { onAsking(device) }
            asking = devices
        case .welcome, .waiting, .refused, .reply: break
        }
    }
}
