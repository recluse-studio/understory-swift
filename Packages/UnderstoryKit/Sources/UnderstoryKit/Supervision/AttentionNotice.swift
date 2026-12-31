// Raises one notice for each thing a thread needs from a person, and never the same one twice.

public struct AttentionNotice: Sendable, Equatable, Identifiable {
    public let thread: ThreadID
    public let title: String
    public let text: String
    /// Unique to the request, so the system replaces and never repeats it.
    public let id: String
}

public struct NoticeBook: Sendable {
    private var seen: Set<String> = []

    public init() {}

    /// Notes what was already waiting when this device connected.
    public mutating func learn(_ threads: [ThreadSummary]) { for thread in threads { _ = take(thread) } }

    public mutating func take(_ thread: ThreadSummary) -> [AttentionNotice] {
        thread.requests.compactMap { request in
            let id = "\(thread.id)/\(request.id)"
            guard seen.insert(id).inserted else { return nil }
            return AttentionNotice(thread: thread.id, title: thread.title, text: request.text, id: id)
        }
    }
}
