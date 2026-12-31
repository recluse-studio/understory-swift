// Proves that a crash in the middle of a write costs only the event being written.
import Foundation
import Testing

@testable import UnderstoryKit

struct ThreadLogTests {
    @Test func replayAfterATornWriteLosesOnlyTheTornEvent() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "thread-log-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        var dice = SeededDice(seed: 41)
        let ids = (0..<3).map { _ in ThreadID() }
        var expected: [ThreadID: ThreadState] = [:]
        let log = try ThreadLog(folder: folder)

        for number in 0..<500 {
            let id = number < 3 ? ids[number] : ids[number == 499 ? 1 : Int.random(in: 0..<3, using: &dice)]
            let time = Date(timeIntervalSince1970: 1_800_000_000 + Double(number) * 0.37)
            if number == 499 { expected[id] = await log.thread(id) }
            try await log.append(Self.kind(number, &dice), to: id, at: time)
            if id != ids[1] || number < 3 { expected[id] = await log.thread(id) }
        }

        let file = folder.appending(path: "\(ids[1]).jsonl")
        let whole = try Data(contentsOf: file)
        let lastLine = try #require(whole.dropLast().lastIndex(of: UInt8(ascii: "\n")))
        let half = lastLine + 1 + (whole.count - lastLine) / 2
        try whole.prefix(half).write(to: file)

        let reopened = try ThreadLog(folder: folder)
        for id in ids { #expect(await reopened.thread(id) == expected[id]) }
        var kept = 0
        for id in ids { kept += try await reopened.events(of: id).count }
        #expect(kept == 499)
        let torn = try Data(contentsOf: folder.appending(path: "\(ids[1]).torn"))
        #expect(torn == whole[(lastLine + 1)..<half])

        let next = try await reopened.append(.renamed("After the crash"), to: ids[1])
        #expect(next.sequence == (expected[ids[1]]?.lastSequence ?? 0) + 1)
        let again = try ThreadLog(folder: folder)
        #expect(await again.thread(ids[1])?.title == "After the crash")
        #expect(await again.unreadable.isEmpty)
    }

    private static func kind(_ number: Int, _ dice: inout SeededDice) -> ThreadEvent.Kind {
        let choice = AgentChoice(agent: "practice")
        guard number > 2 else {
            return .created(
                ThreadOpening(title: "Thread \(number)", project: "/p", folder: "/p/\(number)", choice: choice))
        }
        let request = PendingRequest(
            id: "r\(number % 7)", subject: .command, text: "ls", choices: [.init(id: "y", title: "Allow")])
        let kinds: [ThreadEvent.Kind] = [
            .reply("wörd \(number) "), .reply("“quoted”\n"), .sent(ThreadMessage(text: "Do \(number)")),
            .queued(ThreadMessage(text: "Then \(number)")), .turnStarted(turn: number), .turnEnded(.finished),
            .turnEnded(.failed("No network")), .activity(Activity(id: "a\(number % 5)", title: "Ran ls")),
            .asked(request), .answered(request: "r\(number % 7)", RequestAnswer(choice: "y")),
            .settled(number % 2 == 0),
        ]
        return kinds[Int.random(in: 0..<kinds.count, using: &dice)]
    }
}

/// The same numbers every run, so a failure can be repeated.
private struct SeededDice: RandomNumberGenerator {
    var seed: UInt64
    mutating func next() -> UInt64 {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return seed ^ (seed >> 31)
    }
}
