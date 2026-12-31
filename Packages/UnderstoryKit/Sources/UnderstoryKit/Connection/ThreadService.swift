// Describes what a host offers its devices, whether real agents or the practice agent answer.
import Foundation

public protocol ThreadService: Sendable {
    func overview() async -> (threads: [ThreadSummary], projects: [Project])
    func events(of thread: ThreadID, after sequence: Int) async throws -> [ThreadEvent]
    /// Everything that happens from now on.
    func updates() async -> AsyncStream<ServiceUpdate>
    func perform(_ request: HostRequest) async -> HostReply
}

public enum ServiceUpdate: Sendable, Equatable {
    case event(ThreadEvent)
    case summary(ThreadSummary)
    case removed(ThreadID)
    case projects([Project])
}
