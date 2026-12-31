// Proves that a paired device gets a thread's events once and in order, and that nobody else gets any.
import Foundation
import Testing
import UnderstoryKit

@testable import UnderstoryHost

struct PairedConnectionTests {
    @Test(.timeLimit(.minutes(1)), arguments: Line.allCases)
    func onlyAPairedDeviceFollowsAThread(over line: Line) async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "paired-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let home = HostHome(folder: folder)
        try home.prepare()
        let service = try LoggedThreads(folder: home.threads)
        let thread = try await service.begin()
        let server = ThreadServer(service: service)
        let identity = HostIdentity(id: UUID(), name: "Test host")
        let access = try await server.start(identity: identity, home: home, addresses: ["127.0.0.1"])
        try await server.listen(port: 0, toOtherDevices: false)

        // A device pairs with the code and follows the thread from its start.
        guard case .pairingCode(let text, _) = await access.makePairingCode() else {
            Issue.record("No pairing code")
            return
        }
        let code = try #require(PairingCode(text: text.lowercased()))
        let phone = Listener(PairedComputer(code, deviceName: "Phone"), line)
        await phone.connection.follow(thread, after: 0)
        await phone.connection.start()
        for number in 1...20 { try await service.say("a\(number) ", in: thread) }
        try await phone.wait { $0.sequences.count == 21 }

        // It drops, misses some, comes back and gets only those.
        await phone.connection.stop()
        for number in 1...20 { try await service.say("b\(number) ", in: thread) }
        let paired = try #require(await phone.paired)
        #expect(paired.name == "Test host")
        let returned = Listener(paired, line)
        await returned.connection.follow(thread, after: 21)
        await returned.connection.start()
        for number in 1...20 { try await service.say("c\(number) ", in: thread) }
        try await returned.wait { $0.sequences.count == 40 }
        let seen = await phone.sequences + (await returned.sequences)
        #expect(seen == Array(1...61))

        // The used code and a wrong certificate get nothing.
        let thief = Listener(PairedComputer(code, deviceName: "Thief"), line)
        var elsewhere = PairedComputer(
            name: "Fake", addresses: ["127.0.0.1"], port: code.port, certificateMark: Data(repeating: 7, count: 16),
            credential: paired.credential)
        elsewhere.name = "Fake"
        let fooled = Listener(elsewhere, line)
        for stranger in [thief, fooled] {
            await stranger.connection.follow(thread, after: 0)
            await stranger.connection.start()
            try await stranger.wait { $0.refusal != nil }
            #expect(await stranger.sequences.isEmpty)
            #expect(await stranger.threads.isEmpty)
        }

        // Removing the device cuts it off at once and for good.
        let device = try #require(await access.devices.devices.first)
        #expect(await access.perform(.revoke(device: device.id), for: .device(device.id)) != .done)
        #expect(await access.perform(.revoke(device: device.id), for: .thisComputer) == .done)
        try await returned.wait { $0.refusal == Refusal.notPaired.message }
        try await service.say("secret", in: thread)
        #expect(await returned.sequences.last == 61)

        let files = try FileManager.default.subpathsOfDirectory(atPath: folder.path())
        for file in files where file.hasSuffix("key.pem") || file.hasSuffix("json") || file.hasSuffix("token") {
            let facts = try FileManager.default.attributesOfItem(atPath: folder.appending(path: file).path())
            #expect(facts[.posixPermissions] as? Int == 0o600, "\(file) can be read by others")
        }
        await server.stop()
    }
}

/// The two ways to reach a host: Apple's Network framework, and swift-nio for the command.
enum Line: CaseIterable, Sendable {
    #if canImport(Network)
        case network
    #endif
    case command

    func open(_ computer: PairedComputer) async throws -> any FrameChannel {
        switch self {
        #if canImport(Network)
            case .network: try await NetworkChannel.open(to: computer)
        #endif
        case .command: try await CommandChannel.open(to: computer)
        }
    }
}

/// Collects what one device sees.
private actor Listener {
    let connection: HostConnection
    private(set) var sequences: [Int] = []
    private(set) var threads: [ThreadSummary] = []
    private(set) var refusal: String?
    private(set) var paired: PairedComputer?
    private var watcher: Task<Void, Never>?

    init(_ computer: PairedComputer, _ line: Line) {
        connection = HostConnection(computer) { try await line.open($0) }
        Task { await watch() }
    }

    private func watch() async {
        for await update in connection.updates {
            switch update {
            case .message(.events(let events)): sequences += events.map(\.sequence)
            case .message(.overview(let threads, _)): self.threads = threads
            case .status(.refused(let reason)): refusal = reason
            case .paired(let computer): paired = computer
            default: break
            }
        }
    }

    func wait(until isTrue: @Sendable (isolated Listener) -> Bool) async throws {
        while !isTrue(self) { try await Task.sleep(for: .milliseconds(5)) }
    }
}

/// The smallest service: a history that can be added to.
private actor LoggedThreads: ThreadService {
    private let log: ThreadLog
    private var listeners: [AsyncStream<ServiceUpdate>.Continuation] = []

    init(folder: URL) throws { log = try ThreadLog(folder: folder) }

    func begin() async throws -> ThreadID {
        let id = ThreadID()
        let opening = ThreadOpening(title: "T", project: "/p", folder: "/p", choice: AgentChoice(agent: "practice"))
        try await log.append(.created(opening), to: id)
        return id
    }

    func say(_ text: String, in thread: ThreadID) async throws {
        let event = try await log.append(.reply(text), to: thread)
        for listener in listeners { listener.yield(.event(event)) }
    }

    func overview() async -> (threads: [ThreadSummary], projects: [Project]) {
        (await log.threads.map(ThreadSummary.init), [])
    }

    func events(of thread: ThreadID, after sequence: Int) async throws -> [ThreadEvent] {
        try await log.events(of: thread, after: sequence)
    }

    func updates() -> AsyncStream<ServiceUpdate> {
        let (stream, continuation) = AsyncStream.makeStream(of: ServiceUpdate.self)
        listeners.append(continuation)
        return stream
    }

    func perform(_ request: HostRequest) -> HostReply { .failed("Not here") }
}
