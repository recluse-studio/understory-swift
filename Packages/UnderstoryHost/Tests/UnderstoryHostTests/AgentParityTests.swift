// Proves that every agent tells the same story in the same words, whatever its program says.
import Foundation
import Testing
import UnderstoryKit

@testable import UnderstoryHost

struct AgentParityTests {
    private static let command = "echo understory > proof.txt"

    @Test(.timeLimit(.minutes(1))) func everyAgentTellsTheSameStory() async throws {
        let agents: [(recording: String, make: (AgentEnvironment, String) -> any CodingAgent)] = [
            ("claude", { ClaudeAgent(environment: $0, program: $1) }),
            ("codex", { CodexAgent(environment: $0, program: $1) }),
            ("antigravity", { ProtocolAgent.antigravity($0, program: $1) }),
            ("opencode", { ProtocolAgent.openCode($0, program: $1) }),
        ]
        for (recording, make) in agents {
            let replay = try ReplayedAgent(recording)
            defer { replay.remove() }
            let agent = make(replay.environment, replay.program)
            let session = try await agent.begin(replay.start())
            try await session.send(AgentPrompt(text: "Do the four steps."))
            let seen = try await tell(session.events, to: session)
            await session.end()

            let asks = agent.abilities.asksQuestions
            let expected =
                ["reply", "ask \(Self.command)", "did \(Self.command)"]
                + (asks ? ["question Which color? Red Blue"] : [])
            #expect(Self.story(seen) == expected + ["reply", "finished"], "\(agent.name)")
            #expect(seen.contains { if case .session(let name) = $0 { !name.isEmpty } else { false } }, "\(agent.name)")
            #expect(agent.abilities.permissions.contains(.ask), "\(agent.name)")
            #expect(replay.heard.allSatisfy { $0["mismatch"] == nil }, "\(agent.name)")
            #expect(Self.isAllowed(replay.heard), "\(agent.name) was not told yes")
            #expect(
                !asks || replay.heard.contains { $0.line.contains("Blue") || $0.line.contains("\"q1\":\"2\"") },
                "\(agent.name)")
        }
        #expect(Set(AgentCatalog(environment: AgentEnvironment([:])).agents.map(\.id)).count == 4)
        let joined = AgentFinder.joinEfforts("Fetching\nneon-high\tNeon (High)\nneon-low\tNeon (Low)\nplain\tPlain\n")
        #expect(
            joined == [.init(id: "neon", title: "Neon", efforts: ["low", "high"]), .init(id: "plain", title: "Plain")])
    }

    /// The order of things a person would notice. A step counts once, when it ends.
    private static func story(_ events: [AgentEvent]) -> [String] {
        var story: [String] = []
        for event in events {
            switch event {
            case .reply where story.last != "reply": story.append("reply")
            case .activity(let step) where step.title.hasSuffix(command):
                story.removeAll { $0 == "did \(command)" }
                story.append("did \(command)")
            case .asked(let request) where request.subject == .question:
                story.append((["question", request.text] + request.choices.map(\.title)).joined(separator: " "))
            case .asked(let request): story.append("ask \(request.text)")
            case .ended(let ending): story.append(ending == .finished ? "finished" : "\(ending)")
            default: break
            }
        }
        return story
    }

    private static func isAllowed(_ heard: [JSONValue]) -> Bool {
        heard.contains { message in
            message["response"]["response"]["behavior"] == "allow" || message["result"]["decision"] == "accept"
                || ["allow", "once"].contains(message["result"]["outcome"]["optionId"])
        }
    }
}
