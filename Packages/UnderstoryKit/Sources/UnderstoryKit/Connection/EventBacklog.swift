// Makes sure a device gets each event of the threads it follows once, and in order.

public struct EventBacklog: Sendable {
    private var lastSeen: [ThreadID: Int] = [:]

    public init() {}

    public var threads: [ThreadID: Int] { lastSeen }

    public mutating func follow(_ thread: ThreadID, after sequence: Int) { lastSeen[thread] = sequence }
    public mutating func unfollow(_ thread: ThreadID) { lastSeen[thread] = nil }

    /// Drops events of other threads and events already taken.
    public mutating func take(_ events: [ThreadEvent]) -> [ThreadEvent] {
        events.filter { event in
            guard let last = lastSeen[event.thread], event.sequence > last else { return false }
            lastSeen[event.thread] = event.sequence
            return true
        }
    }
}
