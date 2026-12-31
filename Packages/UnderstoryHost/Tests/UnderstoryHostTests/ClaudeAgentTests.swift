// Proves a Claude Code turn is understood from start to end, and that stopping leaves nothing running.
import Foundation
import Testing
import UnderstoryKit

@testable import UnderstoryHost

struct ClaudeAgentTests {
    @Test(.timeLimit(.minutes(1))) func recordedTurnAsksThenFinishes() async throws {
        let replay = try ReplayedAgent("claude")
        defer { replay.remove() }
        let agent = ClaudeAgent(environment: replay.environment, program: replay.program)
        let session = try await agent.begin(replay.start())
        try await session.send(AgentPrompt(text: "Do the four steps."))
        let seen = try await tell(session.events, to: session)

        let step = try #require(seen.compactMap { if case .activity(let step) = $0 { step.id } else { nil } }.first)
        let requests = seen.compactMap { if case .asked(let request) = $0 { request } else { nil } }
        try #require(requests.count == 2)
        let command = "echo understory > proof.txt"
        #expect(
            seen == [
                .session("claude-session"), .permission(.ask),
                .reply("I'll write proof.txt with the echo command, then ask you the color question."),
                .activity(Activity(id: step, title: "Ran \(command)")), .asked(requests[0]),
                .activity(Activity(id: step, title: "Ran \(command)", detail: "(Bash completed with no output)")),
                .asked(requests[1]), .reply("You chose Blue."), .ended(.finished),
            ])
        #expect(requests[0].subject == .command && requests[0].text == command)
        #expect(requests[1].text == "Which color?" && requests[1].choices.map(\.title) == ["Red", "Blue"])

        let answers = replay.heard.filter { $0["type"] == "control_response" }.map { $0["response"]["response"] }
        try #require(answers.count == 2)
        #expect(answers[0]["behavior"] == "allow" && answers[0]["updatedInput"]["command"] == .string(command))
        #expect(answers[1]["updatedInput"]["answers"] == ["Which color?": "Blue"])
        #expect(replay.heard.allSatisfy { $0["mismatch"] == nil })
        await session.end()

        try await stoppedHalfWay()
    }

    private func stoppedHalfWay() async throws {
        let replay = try ReplayedAgent("claude", hangs: true)
        defer { replay.remove() }
        let agent = ClaudeAgent(environment: replay.environment, program: replay.program)
        let session = try await agent.begin(replay.start())
        try await session.send(AgentPrompt(text: "Do the four steps."))
        var events = session.events.makeAsyncIterator()
        while let event = await events.next() { if case .asked = event { break } }
        let running = try #require(replay.heard.first { $0["helper"].int != nil })
        let ids = try [running["agent"], running["helper"]].map { pid_t(try #require($0.int)) }
        #expect(ids.allSatisfy { kill($0, 0) == 0 })
        await session.interrupt()
        await session.end()
        #expect(await events.next() == .ended(.stopped))
        #expect(await events.next() == nil)
        for _ in 0..<100 where ids.contains(where: { kill($0, 0) == 0 }) {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(ids.allSatisfy { kill($0, 0) != 0 }, "A program was left running")
    }
}
