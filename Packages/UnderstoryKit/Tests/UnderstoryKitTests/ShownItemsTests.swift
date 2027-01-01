// Proves that a command still waiting for an answer is not also listed as one that ran.
import Foundation
import Testing

@testable import UnderstoryKit

struct ShownItemsTests {
    @Test func aStepShowsOnceItsRequestIsAnswered() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "shown-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        let log = try ThreadLog(folder: folder)
        let id = ThreadID()
        let opening = ThreadOpening(
            title: "Harbour", project: "/p", folder: "/p", choice: AgentChoice(agent: "practice"))
        let request = PendingRequest(id: "r", subject: .command, text: "ls", folder: nil, choices: [])
        let asking: [ThreadEvent.Kind] = [
            .created(opening), .turnStarted(turn: 1), .activity(Activity(id: "b", title: "Read Boats.swift")),
            .activity(Activity(id: "a", title: "Ran ls")), .asked(request),
        ]
        for kind in asking { try await log.append(kind, to: id) }
        var steps: Int? { get async { await log.thread(id)?.shownItems.filter(Self.isStep).count } }
        #expect(await steps == 1)
        try await log.append(.answered(request: "r", RequestAnswer(choice: "allow")), to: id)
        #expect(await steps == 2)
    }

    private static func isStep(_ item: ThreadItem) -> Bool {
        if case .activity = item.content { true } else { false }
    }
}
