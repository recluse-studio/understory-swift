// Proves that a device let in gets a thread's events once and in order, and that nobody else gets any.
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
        let access = try await server.start(identity: identity, home: home, addresses: { ["127.0.0.1"] })
        try await server.listen(port: 0, toOtherDevices: false)

        // A new device asks, sees nothing while it waits, and follows the thread once it is allowed.
        let host = FoundHost(id: "host", name: "Test", addresses: ["127.0.0.1"], port: UInt16(await server.port))
        let phone = Listener(PairedComputer(asking: host, deviceName: "Phone"), line)
        await phone.connection.follow(thread, after: 0)
        await phone.connection.start()
        try await phone.wait { $0.isWaiting }
        #expect(await phone.sequences.isEmpty)
        #expect(await phone.threads.isEmpty)
        #expect(await access.perform(.allow(UUID(), true), for: .device(UUID())) != .done)
        try await Self.answer(access, "Phone", true)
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

        // A declined device and a wrong certificate get nothing.
        let thief = Listener(PairedComputer(asking: host, deviceName: "Thief"), line)
        var elsewhere = PairedComputer(
            name: "Fake", addresses: ["127.0.0.1"], port: host.port, certificateMark: Data(repeating: 7, count: 16),
            credential: paired.credential)
        elsewhere.name = "Fake"
        let fooled = Listener(elsewhere, line)
        for stranger in [thief, fooled] {
            await stranger.connection.follow(thread, after: 0)
            await stranger.connection.start()
            if stranger === thief { try await Self.answer(access, "Thief", false) }
            try await stranger.wait { $0.refusal != nil }
            #expect(await stranger.sequences.isEmpty)
            #expect(await stranger.threads.isEmpty)
        }

        // One that leaves while waiting is no longer asked about.
        let passer = Listener(PairedComputer(asking: host, deviceName: "Passer"), line)
        await passer.connection.start()
        try await passer.wait { $0.isWaiting }
        await passer.connection.stop()
        for await asking in await access.waiting.changes() where asking.isEmpty { break }

        // Removing the device cuts it off at once and for good.
        let device = try #require(await access.devices.devices.first)
        #expect(await access.perform(.revoke(device: device.id), for: .device(device.id)) != .done)
        #expect(await access.perform(.revoke(device: device.id), for: .thisComputer) == .done)
        try await returned.wait { $0.refusal == .notPaired }
        try await service.say("secret", in: thread)
        #expect(await returned.sequences.last == 61)

        let files = try FileManager.default.subpathsOfDirectory(atPath: folder.path())
        for file in files where file.hasSuffix("key.pem") || file.hasSuffix("json") || file.hasSuffix("token") {
            let facts = try FileManager.default.attributesOfItem(atPath: folder.appending(path: file).path())
            #expect(facts[.posixPermissions] as? Int == 0o600, "\(file) can be read by others")
        }
        await server.stop()
    }

    /// A device of the person's own, known through Tailscale, is let in without a question.
    @Test(.timeLimit(.minutes(1))) func ownDeviceConnectsAtOnce() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "own-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let home = HostHome(folder: folder)
        try home.prepare()
        let server = ThreadServer(service: try LoggedThreads(folder: home.threads))
        _ = try await server.start(
            identity: HostIdentity(id: UUID(), name: "Test host"), home: home, addresses: { ["127.0.0.1"] },
            isMine: { device, _ in device == "127.0.0.1" })
        try await server.listen(port: 0, toOtherDevices: false)
        let host = FoundHost(id: "host", name: "Test", addresses: ["127.0.0.1"], port: UInt16(await server.port))
        let phone = Listener(PairedComputer(asking: host, deviceName: "Phone"), .command)
        await phone.connection.start()
        try await phone.wait { $0.paired != nil }
        #expect(await !phone.isWaiting)
        await phone.connection.stop()
        await server.stop()
    }

    /// Installing the host again gives it a new certificate. A device must not be stuck with the old one.
    @Test(.timeLimit(.minutes(1)), arguments: Line.allCases, [true, false])
    func deviceRecoversWhenTheHostIsInstalledAgain(over line: Line, isOwnNetwork: Bool) async throws {
        let (first, firstFolder) = try await Self.freshHost(port: 0)
        defer { try? FileManager.default.removeItem(at: firstFolder) }
        let port = await first.port
        let host = FoundHost(id: "host", name: "Test", addresses: ["127.0.0.1"], port: UInt16(port))
        let before = Listener(PairedComputer(asking: host, deviceName: "Phone"), line)
        await before.connection.start()
        try await before.wait { $0.paired != nil }
        let paired = try #require(await before.paired)
        await before.connection.stop()
        await first.stop()

        let phone = Listener(paired, line, isOwnNetwork: isOwnNetwork)
        await phone.connection.start()
        try await phone.wait { $0.changes.count { $0 == .offline } > 2 }
        #expect(await phone.changes.count { $0 == .connecting } == 1, "The screen would change with every try")

        let (second, secondFolder) = try await Self.freshHost(port: port)
        defer { try? FileManager.default.removeItem(at: secondFolder) }
        if !isOwnNetwork {
            try await phone.wait { $0.refusal == .replaced }
            #expect(await phone.paired == nil, "A stranger at this address would have been trusted")
            await phone.connection.askAgain()
        }
        try await phone.wait { $0.paired != nil }
        let again = try #require(await phone.paired)
        #expect(again.id == paired.id && again.certificateMark != paired.certificateMark && !again.isAsking)
        await phone.connection.stop()
        await second.stop()
    }

    /// A router may give the computer another address while the device is away. What it announces leads back to it.
    @Test(.timeLimit(.minutes(1)), arguments: Line.allCases)
    func deviceFollowsAHostThatMoved(over line: Line) async throws {
        let (server, folder) = try await Self.freshHost(port: 0)
        defer { try? FileManager.default.removeItem(at: folder) }
        let port = UInt16(await server.port)
        let first = Listener(
            PairedComputer(
                asking: FoundHost(id: "host", name: "Test", addresses: ["127.0.0.1"], port: port), deviceName: "Phone"),
            line)
        await first.connection.start()
        try await first.wait { $0.paired != nil }
        var lost = try #require(await first.paired)
        #expect(lost.hostID != nil)
        await first.connection.stop()
        lost.addresses = ["127.0.0.1"]
        lost.port = 1
        let phone = Listener(lost, line)
        await phone.connection.start()
        try await phone.wait { $0.changes.contains(.offline) }
        await phone.connection.moved(to: ["127.0.0.1"], port: port)
        try await phone.wait { $0.changes.contains { if case .connected = $0 { true } else { false } } }
        await phone.connection.stop()
        await server.stop()
    }

    /// An app that opens starts to connect and is told to try again at the same moment. The two must not mix.
    @Test(.timeLimit(.minutes(1)), arguments: Line.allCases)
    func hurriedDeviceIsNeverTurnedAway(over line: Line) async throws {
        let (server, folder) = try await Self.freshHost(port: 0)
        defer { try? FileManager.default.removeItem(at: folder) }
        let old = PairedComputer(
            name: "Old", addresses: ["127.0.0.1"], port: UInt16(await server.port),
            certificateMark: Data(repeating: 7, count: 16), credential: .token("old"))
        for round in 0..<40 {
            let phone = Listener(old, line, isOwnNetwork: true)
            await phone.connection.start()
            for _ in 0..<2 {
                try await Task.sleep(for: .microseconds(round * 400))
                await phone.connection.reconnect()
            }
            try await phone.wait {
                $0.refusal != nil || $0.changes.contains { if case .connected = $0 { true } else { false } }
            }
            let changes = await phone.changes
            #expect(await phone.refusal == nil, "Round \(round): \(changes)")
            await phone.connection.stop()
        }
        await server.stop()
    }

    private static func freshHost(port: Int) async throws -> (ThreadServer, URL) {
        let folder = FileManager.default.temporaryDirectory.appending(path: "fresh-\(UUID())")
        let home = HostHome(folder: folder)
        try home.prepare()
        let server = ThreadServer(service: try LoggedThreads(folder: home.threads))
        _ = try await server.start(
            identity: HostIdentity(id: UUID(), name: "Test host"), home: home, addresses: { ["127.0.0.1"] },
            isMine: { _, _ in true })
        try await server.listen(port: port, toOtherDevices: false)
        return (server, folder)
    }

    private static func answer(_ access: HostAccess, _ name: String, _ isAllowed: Bool) async throws {
        for await asking in await access.waiting.changes() {
            guard let device = asking.first(where: { $0.name == name }) else { continue }
            #expect(await access.perform(.allow(device.id, isAllowed), for: .thisComputer) == .done)
            return
        }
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
    private(set) var refusal: Refusal?
    private(set) var changes: [HostConnection.Status] = []
    private(set) var isWaiting = false
    private(set) var paired: PairedComputer?
    private var watcher: Task<Void, Never>?

    init(_ computer: PairedComputer, _ line: Line, isOwnNetwork: Bool? = nil) {
        connection = HostConnection(
            computer, deviceName: isOwnNetwork == nil ? nil : "Phone", isOwnNetwork: { _ in isOwnNetwork == true }
        ) { try await line.open($0) }
        Task { await watch() }
    }

    private func watch() async {
        for await update in connection.updates {
            if case .status(let status) = update { changes.append(status) }
            switch update {
            case .message(.events(let events)): sequences += events.map(\.sequence)
            case .message(.overview(let threads, _)): self.threads = threads
            case .status(.refused(let reason)): refusal = reason
            case .status(.waiting): isWaiting = true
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
