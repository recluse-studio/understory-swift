// Shows one entry in a thread: a message, a reply, a step, a request or how a turn ended.
import Foundation

public struct ThreadItem: Codable, Sendable, Equatable, Identifiable {
    public enum Content: Codable, Sendable, Equatable {
        case message(ThreadMessage)
        case reply(String)
        case activity(Activity)
        case request(PendingRequest, answer: RequestAnswer?)
        case ending(TurnEnding)
        case undone(turn: Int)
    }

    /// The sequence of the event that began it.
    public let id: Int
    public let time: Date
    public internal(set) var content: Content
}
