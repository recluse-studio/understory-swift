// Connects a command to the host on this computer and asks it for things.
import Foundation
import UnderstoryHost
import UnderstoryKit

actor HostClient {
    private let connection: HostConnection
    private(set) var threads: [ThreadSummary] = []
    private(set) var projects: [Project] = []
    /// New devices waiting to be let in.
    private(set) var asking: [AskingDevice] = []
    private var events: [ThreadID: [ThreadEvent]] = [:]
    private var hasOverview = false
    private var problem: String?

    static func connect(_ home: HostHome) async throws -> HostClient {
        guard let computer = HostAddress.local(in: home.folder) else { throw HostProblem.notRunning }
        let client = HostClient(computer)
        try await client.begin()
        return client
    }

    private init(_ computer: PairedComputer) {
        connection = HostConnection(computer) { try await CommandChannel.open(to: $0) }
    }

    private func begin() async throws {
        Task { await listen() }
        await connection.start()
        let deadline = ContinuousClock.now + .seconds(10)
        while !hasOverview {
            if let problem { throw CommandProblem(problem) }
            guard ContinuousClock.now < deadline else { throw HostProblem.notRunning }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    func close() async { await connection.stop() }

    /// Finds a thread by the start of its ID.
    func find(_ start: String) throws -> ThreadSummary {
        let found = threads.filter { $0.id.description.lowercased().hasPrefix(start.lowercased()) }
        guard let first = found.first else {
            throw CommandProblem("No thread starts with \(start). See: understory threads")
        }
        guard found.count == 1 else {
            throw CommandProblem("\(found.count) threads start with \(start). Type more of the ID.")
        }
        return first
    }

    func ask(_ request: HostRequest) async throws -> HostReply {
        let reply = try await connection.ask(request)
        if case .failed(let reason) = reply { throw CommandProblem(reason) }
        return reply
    }

    /// Reads a thread, and if asked waits until it needs a person or its turn has ended.
    func read(_ id: ThreadID, waits: Bool = false, after sequence: Int = 0) async throws -> ThreadState {
        if events[id] == nil { await connection.follow(id, after: 0) }
        while true {
            if let list = events[id], let state = ThreadState(replaying: list) {
                let isSettled =
                    !state.requests.isEmpty || (state.turn > 0 && !state.isWorking && state.queue.isEmpty)
                    || state.failure != nil
                if !waits || (isSettled && state.lastSequence > sequence) { return state }
            }
            if let problem { throw CommandProblem(problem) }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private func listen() async {
        for await update in connection.updates {
            switch update {
            case .status(.refused(let reason)): problem = reason.message
            case .status(.offline) where hasOverview: problem = "The host stopped."
            case .message(.overview(let threads, let projects)):
                (self.threads, self.projects) = (threads, projects)
                hasOverview = true
            case .message(.asking(let devices)): asking = devices
            case .message(.events(let new)): for event in new { events[event.thread, default: []].append(event) }
            default: break
            }
        }
    }
}
