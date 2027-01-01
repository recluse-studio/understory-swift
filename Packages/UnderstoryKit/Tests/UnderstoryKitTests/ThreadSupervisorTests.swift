// Proves that many threads run at once, that each ends as it should, and that only the waiting ones ask.
import Foundation
import Testing

@testable import UnderstoryKit
@testable import UnderstoryTesting

struct ThreadSupervisorTests {
    @Test(.timeLimit(.minutes(1))) func sixThreadsOneAsks() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "supervisor-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let agent = CountingAgent()
        let clock = HeldClock()
        let parts = ThreadSupervisor.Parts(
            folder: folder, workspace: PracticeWorkspace(), agents: { $0 == "practice" ? agent : nil },
            now: { clock.now })
        let supervisor = try await ThreadSupervisor(parts)
        let notices = Task { await Self.collectNotices(from: supervisor.updates()) }

        let messages = [
            "approval": "Fix the tide times that are an hour early",
            "question": "Choose a colour for the harbour lights",
            "queue": "Rename the boats list to fleet", "failure": "Publish the summer sailing guide",
            "finish": "Explain how the harbour chart is drawn", "working": "Add wind speed to the forecast",
        ]
        var ids: [String: ThreadID] = [:]
        for (name, text) in messages {
            let choice = AgentChoice(agent: "practice")
            let new = NewThread(project: "/p", message: ThreadMessage(text: text), choice: choice, usesWorktree: false)
            guard case .started(let id) = await supervisor.perform(.start(new)) else { throw Failure.notStarted }
            ids[name] = id
        }
        let threads = ids
        func state(_ name: String) async throws -> ThreadState {
            let id = try #require(threads[name])
            return try #require(await supervisor.state(of: id))
        }
        func wait(_ name: String, until isTrue: (ThreadState) -> Bool) async throws {
            while !isTrue(try await state(name)) { try await Task.sleep(for: .milliseconds(3)) }
        }

        // Two messages queue behind a turn that waits, then run once each and in order.
        let queue = try #require(threads["queue"])
        try await wait("queue") { $0.turn == 1 && !$0.isWorking }
        #expect(
            await supervisor.perform(.send(queue, ThreadMessage(text: "First, with a question"), now: false)) == .done)
        try await wait("queue") { !$0.requests.isEmpty }
        for text in ["Second", "Third"] {
            #expect(await supervisor.perform(.send(queue, ThreadMessage(text: text), now: false)) == .done)
        }
        #expect(try await state("queue").queue.map(\.text) == ["Second", "Third"])
        for _ in 0..<6 { try await answerNext(queue, supervisor) }
        try await wait("queue") { $0.turn == 4 && !$0.isWorking }

        // Two devices answer the same question. One wins.
        try await wait("question") { !$0.requests.isEmpty }
        let question = try #require(try await state("question").requests.first)
        let id = try #require(threads["question"])
        async let one = supervisor.perform(
            .answer(id, request: question.id, RequestAnswer(choice: question.choices[0].id)))
        async let two = supervisor.perform(
            .answer(id, request: question.id, RequestAnswer(choice: question.choices[1].id)))
        #expect(await [one, two].filter { $0 == .done }.count == 1)

        try await wait("question") { $0.status == .ready }
        try await wait("finish") { $0.status == .ready }
        try await wait("failure") { $0.status == .stopped }
        try await wait("approval") { $0.status == .waiting }
        try await wait("working") { $0.items.count >= 5 }
        #expect(try await state("working").status == .working)
        #expect(try await state("queue").status == .ready)
        #expect(
            await agent.heard.filter { ["First, with a question", "Second", "Third"].contains($0) } == [
                "First, with a question", "Second", "Third",
            ])

        // The host is killed and starts again.
        let heard = await agent.heard.count
        let restarted = try await ThreadSupervisor(parts)
        let working = try #require(threads["working"])
        let interrupted = try #require(await restarted.state(of: working))
        #expect(interrupted.status == .stopped && interrupted.failure == ThreadSupervisor.interrupted)
        try await Task.sleep(for: .milliseconds(50))
        #expect(await agent.heard.count == heard, "Something was sent again")

        // Quiet threads are put away in time. The one that was waiting was interrupted, so it is quiet too.
        clock.move(minutes: 23 * 60)
        #expect(!SettleRule.isDue(interrupted, hours: 24, at: clock.now))
        clock.move(minutes: 61)
        #expect(
            SettleRule.isDue(interrupted, hours: 24, at: clock.now)
                && !SettleRule.isDue(interrupted, hours: nil, at: clock.now))
        #expect(
            !SettleRule.isDue(try await state("approval"), hours: 1, at: clock.now), "A waiting thread was put away")

        await supervisor.stop()
        await restarted.stop()
        notices.cancel()
        let raised = await notices.value
        // One for the approval, one for the question, and two for each of the three practice lessons.
        #expect(raised.count == 8 && Set(raised.map(\.id)).count == 8)
    }

    private enum Failure: Error { case notStarted }

    private func answerNext(_ id: ThreadID, _ supervisor: ThreadSupervisor) async throws {
        while true {
            if let request = await supervisor.state(of: id)?.requests.first {
                let answer = RequestAnswer(choice: request.choices.first?.id)
                #expect(await supervisor.perform(.answer(id, request: request.id, answer)) == .done)
                return
            }
            try await Task.sleep(for: .milliseconds(3))
        }
    }

    private static func collectNotices(from updates: AsyncStream<ServiceUpdate>) async -> [AttentionNotice] {
        var book = NoticeBook()
        var raised: [AttentionNotice] = []
        for await case .summary(let summary) in updates { raised += book.take(summary) }
        return raised
    }
}

/// The practice agent, remembering every message it is sent.
private actor CountingAgent: CodingAgent {
    nonisolated let id = "practice"
    nonisolated let name = "Practice"
    nonisolated let abilities = AgentAbilities(steers: false, asksQuestions: true)
    private(set) var heard: [String] = []

    func begin(_ start: AgentStart) async throws -> any AgentSession {
        CountingSession(inner: try await PracticeAgent().begin(start)) { await self.note($0) }
    }

    private func note(_ text: String) { heard.append(text) }
}

private final class CountingSession: AgentSession {
    let inner: any AgentSession
    let note: @Sendable (String) async -> Void
    var events: AsyncStream<AgentEvent> { inner.events }

    init(inner: any AgentSession, note: @escaping @Sendable (String) async -> Void) {
        self.inner = inner
        self.note = note
    }

    func send(_ prompt: AgentPrompt) async throws {
        await note(prompt.text)
        try await inner.send(prompt)
    }

    func answer(_ request: String, with answer: RequestAnswer) async throws {
        try await inner.answer(request, with: answer)
    }
    func setPermission(_ permission: PermissionChoice) async throws { try await inner.setPermission(permission) }
    func interrupt() async { await inner.interrupt() }
    func end() async { await inner.end() }
}
