// Passes each update to everyone listening, in the order it happened.
import Foundation

final class UpdateFan: @unchecked Sendable {
    private let lock = NSLock()
    private var listeners: [UUID: AsyncStream<ServiceUpdate>.Continuation] = [:]

    func listen() -> AsyncStream<ServiceUpdate> {
        let id = UUID()
        let (stream, listener) = AsyncStream.makeStream(of: ServiceUpdate.self)
        listener.onTermination = { [weak self] _ in self?.lock.withLock { _ = self?.listeners.removeValue(forKey: id) }
        }
        lock.withLock { listeners[id] = listener }
        return stream
    }

    func send(_ update: ServiceUpdate) { lock.withLock { for listener in listeners.values { listener.yield(update) } } }

    func send(_ event: ThreadEvent, _ state: ThreadState) {
        send(.event(event))
        switch event.kind {
        case .reply, .activity: break
        case .deleted: send(.removed(event.thread))
        default: send(.summary(ThreadSummary(state)))
        }
    }
}
