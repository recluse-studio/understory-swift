// Opens a TLS line to a host from the understory command, on Mac and Linux alike.
import Foundation
import NIOConcurrencyHelpers
import NIOCore
import NIOPosix
import NIOSSL
import UnderstoryKit

public actor CommandChannel: FrameChannel {
    private let channel: any Channel
    private let shown: NIOLockedValueBox<Data>
    /// Known once the first frame has arrived.
    public nonisolated var certificateMark: Data { shown.withLockedValue { $0 } }
    private let outbound: AsyncStream<ByteBuffer>.Continuation
    private var frames: AsyncThrowingStream<Data, any Error>.Iterator

    public static func open(to computer: PairedComputer) async throws -> CommandChannel {
        var failure: any Error = ConnectionError.unreachable
        for address in computer.addresses {
            do { return try await CommandChannel(address, computer) } catch { failure = error }
        }
        throw failure
    }

    private init(_ address: String, _ computer: PairedComputer) async throws {
        var settings = TLSConfiguration.makeClientConfiguration()
        settings.minimumTLSVersion = .tlsv13
        // The callback below replaces the usual check: only the known certificate will do, or any the first time.
        settings.certificateVerification = .noHostnameVerification
        // So the system's own list is not read: a bare Linux machine has none, and the line would never open.
        settings.trustRoots = .certificates([])
        let context = try NIOSSLContext(configuration: settings)
        let mark = computer.isAsking ? nil : computer.certificateMark
        let shown = NIOLockedValueBox(Data())
        let line = try await ClientBootstrap(group: .singletonMultiThreadedEventLoopGroup)
            .connectTimeout(.seconds(5))
            .connect(host: address, port: Int(computer.port)) { channel in
                channel.eventLoop.makeCompletedFuture {
                    let tls = try NIOSSLClientHandler(context: context, serverHostname: nil) { chain, verdict in
                        let seen = (try? chain.first?.toDERBytes()).map(HostCertificate.mark) ?? Data()
                        shown.withLockedValue { $0 = seen }
                        let isRight = !seen.isEmpty && (mark == nil || seen == mark)
                        verdict.succeed(isRight ? .certificateVerified : .failed)
                    }
                    let line = channel.pipeline.syncOperations
                    try line.addHandler(tls)
                    try FrameCodec.add(to: line, limit: FrameSizeLimit(FrameLimit.bytes))
                    return try NIOAsyncChannel<ByteBuffer, ByteBuffer>(wrappingChannelSynchronously: channel)
                }
            }
        channel = line.channel
        self.shown = shown
        let (sending, outbound) = AsyncStream.makeStream(of: ByteBuffer.self)
        let (received, inbound) = AsyncThrowingStream.makeStream(of: Data.self)
        self.outbound = outbound
        frames = received.makeAsyncIterator()
        Task {
            do {
                try await line.executeThenClose { incoming, writer in
                    async let writes: Void = { for await frame in sending { try await writer.write(frame) } }()
                    for try await frame in incoming { inbound.yield(Data(frame.readableBytesView)) }
                    outbound.finish()
                    try await writes
                }
                inbound.finish()
            } catch {
                // A line can also break for other reasons, which say nothing about who answered.
                let seen = shown.withLockedValue { $0 }
                let isWrong = mark != nil && !seen.isEmpty && seen != mark
                inbound.finish(throwing: isWrong ? ConnectionError.wrongCertificate : error)
            }
        }
    }

    public func send(_ frame: Data) { outbound.yield(ByteBuffer(bytes: frame)) }

    public func receive() async throws -> Data? {
        var reader = frames
        defer { frames = reader }
        return try await reader.next(isolation: self)
    }

    public func close() async { try? await channel.close() }
}
