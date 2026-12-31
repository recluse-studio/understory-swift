// Lists the files a thread changed, with how much each one changed.

public struct ChangeList: Codable, Sendable, Equatable {
    public struct File: Codable, Sendable, Equatable, Identifiable {
        public enum Kind: String, Codable, Sendable { case added, edited, deleted, renamed }

        public let path: String
        public let earlierPath: String?
        public let kind: Kind
        /// Nil for a file that is not text.
        public let added: Int?
        public let removed: Int?
        public var id: String { path }
        public var isText: Bool { added != nil }
        /// Large changes start folded.
        public var isLarge: Bool { (added ?? 0) + (removed ?? 0) > 400 }

        public init(path: String, earlierPath: String? = nil, kind: Kind, added: Int?, removed: Int?) {
            self.path = path
            self.earlierPath = earlierPath
            self.kind = kind
            self.added = added
            self.removed = removed
        }
    }

    public let files: [File]
    /// Why there is no list, such as a folder without git.
    public let note: String?

    public init(files: [File], note: String? = nil) {
        self.files = files
        self.note = note
    }
}

/// Which changes to show.
public enum ChangeRange: String, Codable, Sendable, CaseIterable {
    case lastTurn, wholeThread
}
