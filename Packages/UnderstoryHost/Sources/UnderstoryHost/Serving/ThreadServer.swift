// Listens for devices over TLS and gives each one its own session.
import Foundation
import NIOCore
import NIOPosix
import NIOSSL
import UnderstoryKit

public actor ThreadServer {
    public static let defaultPort = 47_519
    private static let helloTime: Duration = .seconds(10)

    private let service: any ThreadService
    private var access: HostAccess?
    /// One for each time the address changed. Each ends when its last device leaves.
    private var listening: [Task<Void, Never>] = []
    private var listener: (any Channel)?
    private var sessions: [ObjectIdentifier: (session: DeviceSession, channel: any Channel)] = [:]
    public private(set) var port = 0

    public init(service: any ThreadService) { self.service = service }

    public func start(
        identity: HostIdentity, home: HostHome,
        addresses: @escaping @Sendable () -> [String] = { NetworkAddresses.current },
        isMine: @escaping @Sendable (String, String) async -> Bool = { _, _ in false }
    ) throws -> HostAccess {
        let access = try HostAccess(
            identity: identity, folder: home.folder, revoked: { [weak self] in await self?.cutOff($0) },
            addresses: addresses, isMine: isMine)
        self.access = access
        return access
    }

    /// Listens on this computer only, or on every network when other devices are allowed.
    public func listen(port: Int = defaultPort, toOtherDevices: Bool) async throws {
        guard let access else { return }
        // Devices already connected stay connected.
        try? await listener?.close()
        let context = access.certificate.context
        let server = try await ServerBootstrap(group: .singletonMultiThreadedEventLoopGroup)
            .serverChannelOption(.socketOption(.so_reuseaddr), value: 1)
            .bind(host: toOtherDevices ? "0.0.0.0" : "127.0.0.1", port: port) { channel in
                channel.eventLoop.makeCompletedFuture {
                    let limit = FrameSizeLimit(FrameLimit.beforeWelcome)
                    let line = channel.pipeline.syncOperations
                    try line.addHandler(NIOSSLServerHandler(context: context))
                    try FrameCodec.add(to: line, limit: limit)
                    return (try NIOAsyncChannel<ByteBuffer, ByteBuffer>(wrappingChannelSynchronously: channel), limit)
                }
            }
        listener = server.channel
        self.port = server.channel.localAddress?.port ?? port
        let accepting = Task<Void, Never> {
            try? await server.executeThenClose { devices in
                try await withThrowingDiscardingTaskGroup { group in
                    for try await (channel, limit) in devices {
                        group.addTask { await self.serve(channel, limit: limit, access: access) }
                    }
                }
            }
        }
        listening.append(accepting)
    }

    public func stop() async {
        try? await listener?.close()
        for (_, channel) in sessions.values { try? await channel.close() }
        for task in listening {
            task.cancel()
            await task.value
        }
        listening = []
    }

    private func serve(_ line: NIOAsyncChannel<ByteBuffer, ByteBuffer>, limit: FrameSizeLimit, access: HostAccess) async
    {
        let channel = line.channel
        let key = ObjectIdentifier(channel)
        let deadline = Task {
            try await Task.sleep(for: Self.helloTime)
            try await channel.close()
        }
        defer { deadline.cancel() }
        try? await line.executeThenClose { inbound, outbound in
            let session = DeviceSession(service: service, host: access, limit: limit, outbound: outbound)
            sessions[key] = (session, channel)
            let ends = (channel.remoteAddress?.ipAddress ?? "", channel.localAddress?.ipAddress ?? "")
            channel.closeFuture.whenComplete { _ in Task { await session.leave() } }
            try await session.run(inbound, from: ends.0, at: ends.1) { deadline.cancel() }
        }
        sessions[key] = nil
    }

    private func cutOff(_ device: UUID) async {
        for (session, channel) in sessions.values where await session.holder == .device(device) {
            try? await channel.close()
        }
    }
}
