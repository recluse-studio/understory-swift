// Keeps unsent messages, so switching threads, closing a window or quitting never loses one.
import Foundation
import Observation
import UnderstoryKit

public enum DraftKey: Hashable {
    case newThread
    case thread(ThreadRef)

    var name: String {
        switch self {
        case .newThread: "new"
        case .thread(let ref): "\(ref.computer)/\(ref.thread)"
        }
    }
}

@Observable
public final class DraftStore {
    private var drafts: [String: String]
    @ObservationIgnored private let file: URL

    public init(file: URL) {
        self.file = file
        drafts = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: file))) ?? [:]
    }

    /// Where this app keeps its drafts.
    public static var standard: DraftStore {
        DraftStore(file: URL.applicationSupportDirectory.appending(path: "Understory/drafts.json"))
    }

    public subscript(key: DraftKey) -> String {
        get { drafts[key.name] ?? "" }
        set {
            guard newValue != self[key] else { return }
            drafts[key.name] = newValue.isEmpty ? nil : newValue
            save()
        }
    }

    private func save() {
        try? FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(drafts).write(to: file, options: .atomic)
    }
}
