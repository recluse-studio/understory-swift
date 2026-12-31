// Talks to one connected device: checks who it is, then sends what it follows and does what it asks.
import Foundation
import NIOCore
import UnderstoryKit

actor DeviceSession {
    typealias Outbound = NIOAsyncChannelOutboundWriter<ByteBuffer>

    private let service: any ThreadService
    private let host: HostAccess
    private let limit: FrameSizeLimit
    private let outbound: Outbound
    private let conversation: ServiceConversation
    private(set) var holder: PairedDevices.Holder?

    init(service: any ThreadService, host: HostAccess, limit: FrameSizeLimit, outbound: Outbound) {
        self.service = service
        self.host = host
        self.limit = limit
        self.outbound = outbound
        conversation = ServiceConversation(service) { try await Self.send($0, to: outbound) }
    }

    /// Runs until the device leaves. Throws when it says something it should not.
    func run(_ inbound: NIOAsyncChannelInboundStream<ByteBuffer>, onWelcome: @Sendable () async -> Void) async throws {
        try await withThrowingTaskGroup(of: Void.self) { group in
            defer { group.cancelAll() }
            for try await frame in inbound {
                let message = try JSONDecoder.history.decode(DeviceMessage.self, from: Data(frame.readableBytesView))
                if holder == nil {
                    guard case .hello(let version, let credential) = message, try await admit(version, credential)
                    else { return }
                    await onWelcome()
                    limit.bytes = FrameLimit.bytes
                    group.addTask { try await self.conversation.run() }
                } else if case .request(let number, let request) = message {
                    group.addTask { try await self.send(.reply(number, self.perform(request))) }
                } else {
                    try await conversation.take(message)
                }
            }
        }
    }

    private func admit(_ version: Int, _ credential: Credential) async throws -> Bool {
        guard version == DeviceMessage.protocolVersion else {
            try await send(.refused(version < DeviceMessage.protocolVersion ? .updateDevice : .updateHost))
            return false
        }
        switch credential {
        case .token(let token):
            holder = await host.devices.holder(of: token)
            guard holder != nil else {
                try await send(.refused(.notPaired))
                return false
            }
            try await send(.welcome(host.identity, token: nil))
        case .pairing(let secret, let name):
            guard await host.desk.redeem(secret) else {
                try await send(.refused(.wrongCode))
                return false
            }
            let (device, token) = try await host.devices.add(name: name)
            holder = .device(device.id)
            try await send(.welcome(host.identity, token: token))
        }
        return true
    }

    private func perform(_ request: HostRequest) async -> HostReply {
        if let reply = await host.perform(request, for: holder) { return reply }
        return await service.perform(request)
    }

    private func send(_ message: HostMessage) async throws {
        try await Self.send(message, to: outbound)
    }

    private static func send(_ message: HostMessage, to outbound: Outbound) async throws {
        try await outbound.write(ByteBuffer(bytes: JSONEncoder.history.encode(message)))
    }
}
