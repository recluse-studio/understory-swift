// Keeps a device connected to one host: reconnects by itself and picks each thread up where it left off.
import Foundation

public actor HostConnection {
    public enum Status: Sendable, Equatable {
        case connecting
        /// A person at the computer must allow this device.
        case waiting
        case connected(HostIdentity)
        case offline
        /// Trying again would not help until a person acts.
        case refused(String)
    }

    public enum Update: Sendable, Equatable {
        case status(Status)
        /// The host let this new device in. Save this, so it is known next time.
        case paired(PairedComputer)
        case message(HostMessage)
    }

    public nonisolated let updates: AsyncStream<Update>
    private let announce: AsyncStream<Update>.Continuation
    private let open: @Sendable (PairedComputer) async throws -> any FrameChannel
    /// Looks again before each try, for a host whose address changes when it restarts.
    private let locate: (@Sendable () async throws -> PairedComputer)?
    private var computer: PairedComputer
    private var channel: (any FrameChannel)?
    private var isWelcome = false
    private var backlog = EventBacklog()
    private var waiting: [Int: CheckedContinuation<HostReply, any Error>] = [:]
    private var lastRequest = 0
    private var work: Task<Void, Never>?
    private static let pauses: [Duration] = [.milliseconds(300), .seconds(1), .seconds(3), .seconds(10)]

    public init(
        _ computer: PairedComputer, locate: (@Sendable () async throws -> PairedComputer)? = nil,
        open: @escaping @Sendable (PairedComputer) async throws -> any FrameChannel
    ) {
        self.computer = computer
        self.open = open
        self.locate = locate
        (updates, announce) = AsyncStream.makeStream()
    }

    public func start() {
        guard work == nil else { return }
        work = Task { await stayConnected() }
    }

    public func stop() async {
        work?.cancel()
        work = nil
        await drop()
        announce.finish()
    }

    /// Ends the current line and tries again at once, such as when the app returns to the front.
    public func reconnect() async {
        work?.cancel()
        await drop()
        work = Task { await stayConnected() }
    }

    public func follow(_ thread: ThreadID, after sequence: Int) async {
        backlog.follow(thread, after: sequence)
        if isWelcome { try? await send(.follow(thread, after: sequence)) }
    }

    public func unfollow(_ thread: ThreadID) async {
        backlog.unfollow(thread)
        if isWelcome { try? await send(.unfollow(thread)) }
    }

    public func ask(_ request: HostRequest) async throws -> HostReply {
        guard isWelcome else { throw ConnectionError.closed }
        lastRequest += 1
        let number = lastRequest
        return try await withCheckedThrowingContinuation { reply in
            waiting[number] = reply
            Task {
                do { try await send(.request(number, request)) } catch {
                    waiting.removeValue(forKey: number)?.resume(throwing: ConnectionError.closed)
                }
            }
        }
    }

    private func stayConnected() async {
        var attempt = 0
        while !Task.isCancelled {
            announce.yield(.status(.connecting))
            do {
                try await converse()
            } catch let refusal as Refusal {
                announce.yield(.status(.refused(refusal.message)))
                return await drop()
            } catch ConnectionError.wrongCertificate {
                announce.yield(.status(.refused("A different computer answered at this address. Connect it again.")))
                return await drop()
            } catch {}
            if isWelcome { attempt = 0 }
            await drop()
            guard !Task.isCancelled else { return }
            announce.yield(.status(.offline))
            try? await Task.sleep(for: Self.pauses[min(attempt, Self.pauses.count - 1)])
            attempt += 1
        }
    }

    private func converse() async throws {
        if let locate { computer = try await locate() }
        let channel = try await open(computer)
        guard !Task.isCancelled else { return await channel.close() }
        self.channel = channel
        try await send(.hello(protocolVersion: DeviceMessage.protocolVersion, computer.credential))
        while let frame = try await channel.receive() {
            try await take(JSONDecoder.history.decode(HostMessage.self, from: frame))
        }
    }

    private func take(_ message: HostMessage) async throws {
        switch message {
        case .refused(let refusal): throw refusal
        case .waiting: announce.yield(.status(.waiting))
        case .welcome(let identity, let token, let addresses):
            isWelcome = true
            if let token {
                // Learned once, from the line that was let in. Every later line must show the same certificate.
                computer.certificateMark = channel?.certificateMark ?? Data()
                computer.credential = .token(token)
                computer.name = identity.name
                computer.addresses = addresses + computer.addresses.filter { !addresses.contains($0) }
                announce.yield(.paired(computer))
            }
            announce.yield(.status(.connected(identity)))
            for (thread, sequence) in backlog.threads { try await send(.follow(thread, after: sequence)) }
        case .events(let events):
            let new = backlog.take(events)
            if !new.isEmpty { announce.yield(.message(.events(new))) }
        case .reply(let number, let reply): waiting.removeValue(forKey: number)?.resume(returning: reply)
        default: announce.yield(.message(message))
        }
    }

    private func send(_ message: DeviceMessage) async throws {
        guard let channel else { throw ConnectionError.closed }
        try await channel.send(JSONEncoder.history.encode(message))
    }

    private func drop() async {
        isWelcome = false
        let lost = waiting
        waiting = [:]
        for reply in lost.values { reply.resume(throwing: ConnectionError.closed) }
        await channel?.close()
        channel = nil
    }
}
