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
        case refused(Refusal)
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
    /// What to call this device when it has to ask again. Nil for a connection that never asks by itself.
    private let deviceName: String?
    private let isOwnNetwork: @Sendable (String) -> Bool
    private var computer: PairedComputer
    /// The pairing to go back to if asking again reaches nobody.
    private var earlier: PairedComputer?
    private var channel: (any FrameChannel)?
    private var isWelcome = false
    private var backlog = EventBacklog()
    private var waiting: [Int: CheckedContinuation<HostReply, any Error>] = [:]
    private var lastRequest = 0
    private var work: Task<Void, Never>?
    private static let pauses: [Duration] = [.milliseconds(300), .seconds(1), .seconds(3), .seconds(10)]

    public init(
        _ computer: PairedComputer, deviceName: String? = nil,
        isOwnNetwork: @escaping @Sendable (String) -> Bool = TailscaleAddress.matches,
        locate: (@Sendable () async throws -> PairedComputer)? = nil,
        open: @escaping @Sendable (PairedComputer) async throws -> any FrameChannel
    ) {
        self.computer = computer
        self.open = open
        self.locate = locate
        self.deviceName = deviceName
        self.isOwnNetwork = isOwnNetwork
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
        let old = work
        old?.cancel()
        // One try must be over before the next begins, or they would mix up what each learned.
        work = Task {
            await old?.value
            if !Task.isCancelled { await stayConnected() }
        }
        await drop()
    }

    /// Takes a new place for the same computer, and tries it at once. Its certificate must still be the one known.
    public func moved(to addresses: [String], port: UInt16) async {
        let all = addresses + computer.addresses.filter { !addresses.contains($0) }
        guard !isWelcome, all != computer.addresses || port != computer.port else { return }
        (computer.addresses, computer.port) = (all, port)
        await reconnect()
    }

    /// Asks to be let in again, as a new device would. Only for when a person chose to, since it trusts who answers.
    public func askAgain() async {
        if let deviceName { computer.ask(as: deviceName) }
        await reconnect()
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
        // Said once. Later tries are quiet, or the screen would change back and forth with each of them.
        announce.yield(.status(.connecting))
        while !Task.isCancelled {
            do {
                try await converse()
            } catch _ where Task.isCancelled {
                return await drop()
            } catch let refusal as Refusal {
                announce.yield(.status(.refused(refusal)))
                return await drop()
            } catch ConnectionError.wrongCertificate {
                await drop()
                if askOnOwnNetwork() { continue }
                // Closing the line takes a moment, and a newer try may have begun in it.
                guard !Task.isCancelled else { return }
                announce.yield(.status(.refused(.replaced)))
                return
            } catch {}
            guard !Task.isCancelled else { return await drop() }
            if let earlier, channel == nil {
                (computer, self.earlier) = (earlier, nil)
                announce.yield(.status(.refused(.replaced)))
                return
            }
            if isWelcome { attempt = 0 }
            await drop()
            guard !Task.isCancelled else { return }
            announce.yield(.status(.offline))
            try? await Task.sleep(for: Self.pauses[min(attempt, Self.pauses.count - 1)])
            attempt += 1
        }
    }

    /// A computer set up afresh has a new certificate. Nobody else can answer at its address on the person's own
    /// network, so there it is safe to ask again at once.
    private func askOnOwnNetwork() -> Bool {
        let own = computer.addresses.filter(isOwnNetwork)
        guard let deviceName, earlier == nil, !own.isEmpty, !Task.isCancelled else { return false }
        earlier = computer
        computer.addresses = own
        computer.ask(as: deviceName)
        return true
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
        try Task.checkCancellation()
        switch message {
        case .refused(let refusal): throw refusal
        case .waiting: announce.yield(.status(.waiting))
        case .welcome(let identity, let token, let addresses):
            isWelcome = true
            let before = computer
            learn(identity, addresses)
            if let token {
                // Learned once, from the line that was let in. Every later line must show the same certificate.
                computer.certificateMark = channel?.certificateMark ?? Data()
                computer.credential = .token(token)
                earlier = nil
            }
            if computer != before { announce.yield(.paired(computer)) }
            announce.yield(.status(.connected(identity)))
            for (thread, sequence) in backlog.threads { try await send(.follow(thread, after: sequence)) }
        case .events(let events):
            let new = backlog.take(events)
            if !new.isEmpty { announce.yield(.message(.events(new))) }
        case .reply(let number, let reply): waiting.removeValue(forKey: number)?.resume(returning: reply)
        default: announce.yield(.message(message))
        }
    }

    /// The computer says each time who it is and where, so the next try goes to the right place.
    private func learn(_ identity: HostIdentity, _ addresses: [String]) {
        guard locate == nil else { return }
        computer.name = identity.name
        computer.hostID = identity.id
        let older = computer.addresses.filter { !addresses.contains($0) }
        computer.addresses = addresses + older.prefix(4)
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
        let line = channel
        channel = nil
        await line?.close()
    }
}
