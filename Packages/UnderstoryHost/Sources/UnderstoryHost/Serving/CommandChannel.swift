// Opens a TLS line to a host from the understory command, on Mac and Linux alike.
import Foundation
import NIOCore
import NIOPosix
import NIOSSL
import UnderstoryKit

public actor CommandChannel: FrameChannel {
    private let channel: any Channel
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
        // The callback below replaces the usual check: only the paired certificate will do.
        settings.certificateVerification = .noHostnameVerification
        let context = try NIOSSLContext(configuration: settings)
        let mark = computer.certificateMark
        let line = try await ClientBootstrap(group: .singletonMultiThreadedEventLoopGroup)
            .connectTimeout(.seconds(5))
            .connect(host: address, port: Int(computer.port)) { channel in
                channel.eventLoop.makeCompletedFuture {
                    let tls = try NIOSSLClientHandler(context: context, serverHostname: nil) { chain, verdict in
                        let isPaired = (try? chain.first?.toDERBytes()).map { HostCertificate.mark(of: $0) == mark }
                        verdict.succeed(isPaired == true ? .certificateVerified : .failed)
                    }
                    let line = channel.pipeline.syncOperations
                    try line.addHandler(tls)
                    try FrameCodec.add(to: line, limit: FrameSizeLimit(FrameLimit.bytes))
                    return try NIOAsyncChannel<ByteBuffer, ByteBuffer>(wrappingChannelSynchronously: channel)
                }
            }
        channel = line.channel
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
            } catch is NIOSSLError {
                inbound.finish(throwing: ConnectionError.wrongCertificate)
            } catch {
                inbound.finish(throwing: error)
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
