// Holds everything known about a thread, built by applying its events in order.
import Foundation

public struct ThreadState: Codable, Sendable, Equatable, Identifiable {
    public let id: ThreadID
    public private(set) var title: String
    public let project: String
    public let folder: String
    public let branch: String?
    public private(set) var choice: AgentChoice
    public private(set) var items: [ThreadItem] = []
    public private(set) var queue: [ThreadMessage] = []
    public private(set) var session: String?
    public private(set) var turn = 0
    public private(set) var savedTurn: SavedTurn?
    public private(set) var isWorking = false
    public private(set) var isSettled = false
    public private(set) var isPinned = false
    public private(set) var isDeleted = false
    public private(set) var failure: String?
    public private(set) var lastSequence: Int
    public private(set) var changedAt: Date

    /// The files as they were around the last turn, by git object.
    public struct SavedTurn: Codable, Sendable, Equatable {
        public let turn: Int
        public let before: String
        public let after: String
    }

    /// Nil unless the event is the one that creates a thread.
    public init?(_ event: ThreadEvent) {
        guard case .created(let opening) = event.kind else { return nil }
        id = event.thread
        title = opening.title
        project = opening.project
        folder = opening.folder
        branch = opening.branch
        choice = opening.choice
        lastSequence = event.sequence
        changedAt = event.time
    }

    /// Rebuilds a thread from its events. Nil when the first is missing.
    public init?(replaying events: [ThreadEvent]) {
        guard let first = events.first, var state = ThreadState(first) else { return nil }
        for event in events.dropFirst() { state.apply(event) }
        self = state
    }

    public var requests: [PendingRequest] {
        items.compactMap { if case .request(let request, nil) = $0.content { request } else { nil } }
    }

    public var status: ThreadStatus {
        if !requests.isEmpty { return .waiting }
        if isWorking { return .working }
        if isSettled { return .settled }
        return failure == nil ? .ready : .stopped
    }

    public mutating func apply(_ event: ThreadEvent) {
        guard event.sequence > lastSequence else { return }
        lastSequence = event.sequence
        changedAt = event.time
        switch event.kind {
        case .created, .unrecognized: break
        case .sent(let message):
            isSettled = false
            failure = nil
            add(.message(message), event)
        case .queued(let message): replaceQueued(message)
        case .unqueued(let id): queue.removeAll { $0.id == id }
        case .chose(let choice): self.choice = choice
        case .sessionNamed(let name): session = name
        case .turnStarted(let turn):
            self.turn = turn
            isWorking = true
        case .turnSaved(let turn, let before, let after):
            savedTurn = SavedTurn(turn: turn, before: before, after: after)
        case .turnUndone(let turn):
            savedTurn = nil
            add(.undone(turn: turn), event)
        case .turnEnded(let ending): end(ending, event)
        case .reply(let text): addReply(text, event)
        case .activity(let activity): addActivity(activity, event)
        case .asked(let request): add(.request(request, answer: nil), event)
        case .answered(let request, let answer): record(answer, for: request)
        case .settled(let isSettled): self.isSettled = isSettled
        case .pinned(let isPinned): self.isPinned = isPinned
        case .renamed(let title): self.title = title
        case .deleted: isDeleted = true
        }
    }

    private mutating func add(_ content: ThreadItem.Content, _ event: ThreadEvent) {
        items.append(ThreadItem(id: event.sequence, time: event.time, content: content))
    }

    private mutating func replaceQueued(_ message: ThreadMessage) {
        if let index = queue.firstIndex(where: { $0.id == message.id }) {
            queue[index] = message
        } else {
            queue.append(message)
        }
    }

    private mutating func addReply(_ text: String, _ event: ThreadEvent) {
        if case .reply(let earlier)? = items.last?.content {
            items[items.count - 1].content = .reply(earlier + text)
        } else {
            add(.reply(text), event)
        }
    }

    /// A step reported again, such as when a command finishes, replaces its first report.
    /// What to show. A step that still waits for an answer is left out, since its request says the same.
    public var shownItems: [ThreadItem] {
        let waiting = requests.map(\.text).filter { !$0.isEmpty }
        return items.filter { item in
            guard case .activity(let step) = item.content, step.detail.isEmpty else { return true }
            return !waiting.contains { step.title.hasSuffix($0) }
        }
    }

    private mutating func addActivity(_ activity: Activity, _ event: ThreadEvent) {
        let index = items.lastIndex {
            if case .activity(let step) = $0.content { step.id == activity.id } else { false }
        }
        if let index { items[index].content = .activity(activity) } else { add(.activity(activity), event) }
    }

    /// Requests left open when a turn ends can no longer be answered.
    private mutating func end(_ ending: TurnEnding, _ event: ThreadEvent) {
        isWorking = false
        for request in requests { record(RequestAnswer(), for: request.id) }
        if case .failed(let reason) = ending { failure = reason }
        if ending != .finished { add(.ending(ending), event) }
    }

    private mutating func record(_ answer: RequestAnswer, for id: String) {
        for index in items.indices.reversed() {
            guard case .request(let request, nil) = items[index].content, request.id == id else { continue }
            items[index].content = .request(request, answer: answer)
            return
        }
    }
}
