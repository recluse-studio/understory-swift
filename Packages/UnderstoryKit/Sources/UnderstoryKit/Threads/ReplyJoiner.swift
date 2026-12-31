// Joins streamed reply text, so a long reply is saved ten times a second and not once a word.
import Foundation

public struct ReplyJoiner: Sendable {
    public static let interval: TimeInterval = 0.1
    private var text = ""
    private var began: Date?

    public init() {}

    /// Returns the text gathered so far once the interval has passed.
    public mutating func add(_ piece: String, at time: Date) -> String? {
        text += piece
        let start = began ?? time
        began = start
        return time.timeIntervalSince(start) >= Self.interval ? flush() : nil
    }

    public mutating func flush() -> String? {
        defer {
            text = ""
            began = nil
        }
        return text.isEmpty ? nil : text
    }
}
