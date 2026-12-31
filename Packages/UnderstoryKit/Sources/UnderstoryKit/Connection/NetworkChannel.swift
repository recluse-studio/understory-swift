// Opens a TLS line to a host with Apple's Network framework, trusting only the certificate it knows.
#if canImport(Network)
    import CryptoKit
    import Foundation
    import Network
    import Security

    public final class NetworkChannel: FrameChannel {
        private let connection: NWConnection
        public let certificateMark: Data

        private init(_ connection: NWConnection, _ certificateMark: Data) {
            self.connection = connection
            self.certificateMark = certificateMark
        }

        /// Tries every address at once and keeps the first with the right certificate, unless the computer is new.
        public static func open(to computer: PairedComputer) async throws -> NetworkChannel {
            guard !computer.isAsking else { return try await openFirst(computer) }
            return try await openFastest(computer)
        }

        /// Asks in order, since a computer knows its owner's devices by their Tailscale address, which comes first.
        private static func openFirst(_ computer: PairedComputer) async throws -> NetworkChannel {
            for address in computer.addresses {
                try Task.checkCancellation()
                if let channel = try? await open(address, port: computer.port, certificateMark: nil) { return channel }
            }
            throw ConnectionError.unreachable
        }

        private static func openFastest(_ computer: PairedComputer) async throws -> NetworkChannel {
            try await withThrowingTaskGroup(of: NetworkChannel.self) { group in
                for address in computer.addresses {
                    group.addTask {
                        try await open(address, port: computer.port, certificateMark: computer.certificateMark)
                    }
                }
                var failure: any Error = ConnectionError.unreachable
                var winner: NetworkChannel?
                while let result = await group.nextResult() {
                    switch result {
                    case .success(let channel):
                        if winner == nil { winner = channel } else { await channel.close() }
                        group.cancelAll()
                    case .failure(let error):
                        if error as? ConnectionError == .wrongCertificate { failure = error }
                    }
                }
                guard let winner else { throw failure }
                return winner
            }
        }

        private static func open(_ address: String, port: UInt16, certificateMark: Data?) async throws
            -> NetworkChannel
        {
            guard let port = NWEndpoint.Port(rawValue: port) else { throw ConnectionError.unreachable }
            let queue = DispatchQueue(label: "studio.recluse.understory.connection")
            let pinned = NWProtocolTLS.Options()
            let shown = ShownCertificate()
            sec_protocol_options_set_min_tls_protocol_version(pinned.securityProtocolOptions, .TLSv13)
            sec_protocol_options_set_verify_block(
                pinned.securityProtocolOptions,
                { _, trust, complete in
                    let chain = SecTrustCopyCertificateChain(sec_trust_copy_ref(trust).takeRetainedValue())
                    let certificate = (chain as? [SecCertificate])?.first.map { SecCertificateCopyData($0) as Data }
                    let mark = certificate.map {
                        Data(Data(SHA256.hash(data: $0)).prefix(PairedComputer.markLength))
                    }
                    let isRight = mark != nil && (certificateMark == nil || mark == certificateMark)
                    shown.note(mark, isRight: isRight)
                    complete(isRight)
                }, queue)
            let transport = NWProtocolTCP.Options()
            transport.connectionTimeout = 5
            transport.enableKeepalive = true
            transport.keepaliveIdle = 15
            let connection = NWConnection(
                host: NWEndpoint.Host(address), port: port, using: NWParameters(tls: pinned, tcp: transport))
            let ready = AsyncThrowingStream<Void, any Error> { stream in
                connection.stateUpdateHandler = { state in
                    switch state {
                    case .ready: stream.finish()
                    case .failed, .waiting, .cancelled:
                        let isWrong = shown.isWrong
                        stream.finish(
                            throwing: isWrong ? ConnectionError.wrongCertificate : ConnectionError.unreachable)
                    default: break
                    }
                }
            }
            connection.start(queue: queue)
            do {
                for try await _ in ready {}
                try Task.checkCancellation()
            } catch {
                connection.cancel()
                throw error
            }
            connection.stateUpdateHandler = nil
            return NetworkChannel(connection, shown.mark)
        }

        public func send(_ frame: Data) async throws {
            guard frame.count <= FrameLimit.bytes else { throw ConnectionError.tooLarge }
            let length = withUnsafeBytes(of: UInt32(frame.count).bigEndian) { Data($0) }
            try await withCheckedThrowingContinuation { (sent: CheckedContinuation<Void, any Error>) in
                connection.send(
                    content: length + frame,
                    completion: .contentProcessed { error in
                        if let error { sent.resume(throwing: error) } else { sent.resume() }
                    })
            }
        }

        public func receive() async throws -> Data? {
            guard let header = try await read(4) else { return nil }
            let length = header.reduce(0) { $0 << 8 | Int($1) }
            guard length <= FrameLimit.bytes else { throw ConnectionError.tooLarge }
            return length == 0 ? Data() : try await read(length)
        }

        public func close() async { connection.cancel() }

        private func read(_ count: Int) async throws -> Data? {
            try await withCheckedThrowingContinuation { (read: CheckedContinuation<Data?, any Error>) in
                connection.receive(minimumIncompleteLength: count, maximumLength: count) { data, _, _, error in
                    if let error { read.resume(throwing: error) } else { read.resume(returning: data) }
                }
            }
        }
    }

    /// Remembers, across Network's callbacks, which certificate was shown and whether it was the right one.
    private final class ShownCertificate: @unchecked Sendable {
        private let lock = NSLock()
        private var noted: (mark: Data, isRight: Bool)?
        var mark: Data { lock.withLock { noted?.mark ?? Data() } }
        var isWrong: Bool { lock.withLock { noted?.isRight == false } }
        func note(_ mark: Data?, isRight: Bool) { lock.withLock { noted = (mark ?? Data(), isRight) } }
    }
#endif
