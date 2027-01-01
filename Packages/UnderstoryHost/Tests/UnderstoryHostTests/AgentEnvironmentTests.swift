// Proves that agents are found in their usual places, after the places a person chose.
import Testing

@testable import UnderstoryHost

struct AgentEnvironmentTests {
    @Test func usualFoldersComeLastAndOnce() {
        let busy = AgentEnvironment.withUsualFolders("", home: "/Users/harbour/").split(separator: ":")
        #expect(busy.contains("/Users/harbour/.local/bin") && busy.contains("/opt/homebrew/bin"))
        let chosen = AgentEnvironment.withUsualFolders("/mine:/usr/bin", home: "/Users/harbour").split(separator: ":")
        #expect(chosen.prefix(2) == ["/mine", "/usr/bin"])
        #expect(chosen.count { $0 == "/usr/bin" } == 1)
    }
}
