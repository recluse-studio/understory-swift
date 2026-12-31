// Joins an app to a pretend host inside it, in place of a network.
import Foundation

public actor PracticeLine: FrameChannel {
    private let service: any ThreadService
    private let name: String
    private let pairing = PracticePairing()
    private let frames: AsyncStream<Data>
    private let deliver: AsyncStream<Data>.Continuation
    private var conversation: ServiceConversation?
    private var telling: Task<Void, any Error>?

    public init(_ service: any ThreadService, name: String = "Practice Computer") {
        self.service = service
        self.name = name
        (frames, deliver) = AsyncStream.makeStream()
    }

    /// The computer a practice connection says it is. It has no address.
    public static var computer: PairedComputer {
        PairedComputer(
            name: "Practice Computer", addresses: [], port: 0, certificateMark: Data(), credential: .token(""))
    }

    public func send(_ frame: Data) async throws {
        switch try JSONDecoder.history.decode(DeviceMessage.self, from: frame) {
        case .hello:
            let deliver = deliver
            try Self.write(.welcome(HostIdentity(id: UUID(), name: name), token: nil), to: deliver)
            let conversation = ServiceConversation(service) { try Self.write($0, to: deliver) }
            self.conversation = conversation
            telling = Task { try await conversation.run() }
        case .request(let number, let request):
            Task {
                let paired = await pairing.answer(request)
                let reply = if let paired { paired } else { await service.perform(request) }
                try? Self.write(.reply(number, reply), to: deliver)
            }
        case let message: try await conversation?.take(message)
        }
    }

    public func receive() async throws -> Data? {
        var next = frames.makeAsyncIterator()
        return await next.next()
    }

    public func close() {
        telling?.cancel()
        deliver.finish()
    }

    private static func write(_ message: HostMessage, to deliver: AsyncStream<Data>.Continuation) throws {
        deliver.yield(try JSONEncoder.history.encode(message))
    }
}
