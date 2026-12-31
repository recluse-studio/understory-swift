// Says what Understory does, once, to someone opening it for the first time.
import PoiseKit

enum FirstRunContent {
    static let content = PoiseFirstRunContent(
        appName: "Understory", summary: "Run coding agents, and step in when they need you.",
        steps: [
            "Choose a project folder and say what the agent should do.",
            "Answer when a thread asks. Until then it works by itself.",
            "Look through the changed files, and undo a turn you do not want.",
        ])
}
