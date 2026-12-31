// Records one thing that happened in a thread. A thread is the sum of its events.
import Foundation

public struct ThreadEvent: Codable, Sendable, Equatable {
    public let sequence: Int
    public let time: Date
    public let thread: ThreadID
    public let kind: Kind

    public init(sequence: Int, time: Date, thread: ThreadID, kind: Kind) {
        self.sequence = sequence
        self.time = time
        self.thread = thread
        self.kind = kind
    }

    public enum Kind: Codable, Sendable, Equatable {
        case created(ThreadOpening)
        case sent(ThreadMessage)
        case queued(ThreadMessage)
        case unqueued(UUID)
        case chose(AgentChoice)
        case sessionNamed(String)
        case turnStarted(turn: Int)
        case turnSaved(turn: Int, before: String, after: String)
        case turnUndone(turn: Int)
        case turnEnded(TurnEnding)
        case reply(String)
        case activity(Activity)
        case asked(PendingRequest)
        case answered(request: String, RequestAnswer)
        case settled(Bool)
        case pinned(Bool)
        case renamed(String)
        case deleted
        /// Written by a newer Understory. Kept in the file and skipped on screen.
        case unrecognized
    }

    /// An event worth waiting for the disk: losing it would repeat work or lose an answer.
    var mustReachDisk: Bool {
        switch kind {
        case .reply, .activity: false
        default: true
        }
    }

    public init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        sequence = try fields.decode(Int.self, forKey: .sequence)
        time = try fields.decode(Date.self, forKey: .time)
        thread = try fields.decode(ThreadID.self, forKey: .thread)
        kind = (try? fields.decode(Kind.self, forKey: .kind)) ?? .unrecognized
    }
}

/// How a thread began: where it works and with which agent.
public struct ThreadOpening: Codable, Sendable, Equatable {
    public let title: String
    public let project: String
    public let folder: String
    public let branch: String?
    public let choice: AgentChoice

    public init(title: String, project: String, folder: String, branch: String? = nil, choice: AgentChoice) {
        self.title = title
        self.project = project
        self.folder = folder
        self.branch = branch
        self.choice = choice
    }
}

public enum TurnEnding: Codable, Sendable, Equatable {
    case finished
    /// A person stopped it.
    case stopped
    /// It could not go on. The text says why and what to do.
    case failed(String)
}

/// One step an agent took, such as a command or an edit.
public struct Activity: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    public let detail: String
    public let isFailure: Bool

    public init(id: String, title: String, detail: String = "", isFailure: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.isFailure = isFailure
    }
}
