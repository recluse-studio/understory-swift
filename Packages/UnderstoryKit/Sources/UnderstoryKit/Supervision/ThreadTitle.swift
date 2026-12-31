// Names a thread from the first line of its first message.

enum ThreadTitle {
    private static let limit = 60

    static func title(for message: String) -> String {
        let line = message.split(whereSeparator: \.isNewline).first.map(String.init) ?? "New thread"
        let words = line.trimmingPrefix { $0.isWhitespace || $0 == "#" }
        guard words.count > limit else { return String(words) }
        let short = words.prefix(limit)
        return String(short.lastIndex(of: " ").map { short[..<$0] } ?? short) + "…"
    }
}
