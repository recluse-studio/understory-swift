// Tells one welcome device what happens in the threads it follows, once and in order.
import Foundation

public actor ServiceConversation {
    private let service: any ThreadService
    private let send: @Sendable (HostMessage) async throws -> Void
    private var backlog = EventBacklog()
    private var held: [ThreadID: [ThreadEvent]] = [:]

    public init(_ service: any ThreadService, send: @escaping @Sendable (HostMessage) async throws -> Void) {
        self.service = service
        self.send = send
    }

    /// Sends every thread and project, then each change until the device leaves.
    public func run() async throws {
        let updates = await service.updates()
        try await sendOverview()
        for await update in updates { try await pass(update) }
    }

    public func take(_ message: DeviceMessage) async throws {
        switch message {
        case .follow(let thread, let sequence):
            // New events are held while the missed ones are read, so none is lost or out of order.
            held[thread] = []
            let missed = (try? await service.events(of: thread, after: sequence)) ?? []
            backlog.follow(thread, after: sequence)
            let new = backlog.take(missed + (held.removeValue(forKey: thread) ?? []))
            for start in stride(from: 0, to: new.count, by: 500) {
                try await send(.events(Array(new[start..<min(start + 500, new.count)])))
            }
        case .unfollow(let thread): backlog.unfollow(thread)
        case .hello, .request: throw ConnectionError.closed
        }
    }

    private func pass(_ update: ServiceUpdate) async throws {
        switch update {
        case .event(let event):
            if held[event.thread] != nil {
                held[event.thread]?.append(event)
                return
            }
            let new = backlog.take([event])
            if !new.isEmpty { try await send(.events(new)) }
        case .summary(let summary): try await send(.summary(summary))
        case .removed(let thread): try await send(.removed(thread))
        case .projects: try await sendOverview()
        }
    }

    private func sendOverview() async throws {
        let (threads, projects) = await service.overview()
        try await send(.overview(threads, projects))
    }
}
