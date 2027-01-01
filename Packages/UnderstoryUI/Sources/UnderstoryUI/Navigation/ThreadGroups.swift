// Puts threads in the order a person should see them: waiting, pinned, recent, then settled.
import Foundation
import UnderstoryKit

struct ThreadGroups {
    struct Entry: Identifiable {
        let ref: ThreadRef
        let summary: ThreadSummary
        let project: String
        let computer: String
        /// The status is part of it: a row that moves to another group is drawn anew, never left as it was.
        var id: String { "\(ref) \(summary.status)" }
    }

    private(set) var waiting: [Entry] = []
    private(set) var pinned: [Entry] = []
    private(set) var recent: [Entry] = []
    private(set) var settled: [Entry] = []

    init(_ computers: [ComputerModel], search: String = "") {
        let letters = search.trimmingCharacters(in: .whitespaces)
        for computer in computers {
            let names = Dictionary(computer.projects.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
            for thread in computer.threads {
                let project = names[thread.project] ?? URL(filePath: thread.project).lastPathComponent
                let entry = Entry(
                    ref: ThreadRef(computer: computer.id, thread: thread.id), summary: thread, project: project,
                    computer: computer.name)
                let text = [thread.title, project, computer.name, thread.branch ?? ""].joined(separator: "\n")
                if letters.isEmpty || text.localizedStandardContains(letters) { place(entry) }
            }
        }
        waiting.sort { ($0.summary.waitingSince ?? .distantFuture) < ($1.summary.waitingSince ?? .distantFuture) }
        pinned.sort { $0.summary.changedAt > $1.summary.changedAt }
        recent.sort { $0.summary.changedAt > $1.summary.changedAt }
        settled.sort { $0.summary.changedAt > $1.summary.changedAt }
    }

    /// The one that has waited longest. Only this may draw attention.
    var oldestWaiting: ThreadRef? { waiting.first?.ref }
    var isEmpty: Bool { waiting.isEmpty && pinned.isEmpty && recent.isEmpty && settled.isEmpty }
    var inOrder: [Entry] { waiting + pinned + recent + settled }

    private mutating func place(_ entry: Entry) {
        switch entry.summary.status {
        case .waiting: waiting.append(entry)
        case .settled: settled.append(entry)
        default: if entry.summary.isPinned { pinned.append(entry) } else { recent.append(entry) }
        }
    }
}
