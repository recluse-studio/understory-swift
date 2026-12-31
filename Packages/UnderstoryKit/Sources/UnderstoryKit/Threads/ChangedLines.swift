// Holds the changed lines of one file, with a few unchanged lines around them.

public struct ChangedLines: Codable, Sendable, Equatable {
    public struct Line: Codable, Sendable, Equatable {
        public enum Kind: String, Codable, Sendable { case same, added, removed, gap }

        public let kind: Kind
        /// Line numbers before and after the change.
        public let before: Int?
        public let after: Int?
        public let text: String

        public init(kind: Kind, before: Int? = nil, after: Int? = nil, text: String) {
            self.kind = kind
            self.before = before
            self.after = after
            self.text = text
        }
    }

    public let lines: [Line]

    public init(lines: [Line]) { self.lines = lines }

    /// Reads what `git diff` prints for one file.
    public init(patch: String) {
        var lines: [Line] = []
        var (before, after) = (0, 0)
        var isInside = false
        for text in patch.split(separator: "\n", omittingEmptySubsequences: false) {
            if text.hasPrefix("@@") {
                let numbers = text.split(separator: " ").dropFirst().prefix(2).compactMap { part in
                    part.dropFirst().split(separator: ",").first.flatMap { Int($0) }
                }
                guard numbers.count == 2 else { continue }
                (before, after) = (numbers[0], numbers[1])
                let place = text.dropFirst(2).firstRange(of: "@@").map { String(text[$0.upperBound...]) } ?? ""
                if isInside || before > 1 {
                    lines.append(Line(kind: .gap, text: place.trimmingPrefix(" ").description))
                }
                isInside = true
            } else if isInside, let mark = text.first {
                let words = String(text.dropFirst())
                switch mark {
                case "+":
                    lines.append(Line(kind: .added, after: after, text: words))
                    after += 1
                case "-":
                    lines.append(Line(kind: .removed, before: before, text: words))
                    before += 1
                case " ":
                    lines.append(Line(kind: .same, before: before, after: after, text: words))
                    before += 1
                    after += 1
                default: break
                }
            }
        }
        self.lines = lines
    }
}
