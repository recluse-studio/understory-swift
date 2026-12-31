// Carries out the commands that read and run threads.
import Foundation
import UnderstoryHost
import UnderstoryKit

enum ThreadCommands {
    static func threads(_ words: CommandWords, _ client: HostClient) async throws {
        try words.check(allows: ["json"])
        let threads = await client.threads
        print(
            words.has("json")
                ? try ThreadPrinter.json(threads) : ThreadPrinter.list(threads, projects: await client.projects))
    }

    static func show(_ words: CommandWords, _ client: HostClient) async throws {
        try words.check(allows: ["json", "wait"])
        var words = words
        let thread = try await client.find(words.next("a thread's ID"))
        try await show(thread.id, words, client)
    }

    static func start(_ words: CommandWords, _ client: HostClient) async throws {
        try words.check(allows: ["json", "wait", "here", "project", "agent", "model", "effort", "permission"])
        var words = words
        let text = try words.rest("what the agent should do")
        guard case .settings(let settings) = try await client.ask(.readSettings) else { return }
        var choice = settings.newThread
        if let agent = words.option("agent"), agent != choice.agent { choice = AgentChoice(agent: agent) }
        choice.model = words.option("model") ?? choice.model
        choice.effort = words.option("effort") ?? choice.effort
        if let name = words.option("permission") {
            guard let permission = PermissionChoice(rawValue: name) else {
                throw CommandProblem("--permission is one of: ask, auto, full.")
            }
            choice.permission = permission
        }
        let project = try await project(words.option("project"), client)
        let new = NewThread(
            project: project, message: ThreadMessage(text: text), choice: choice,
            usesWorktree: words.has("here") ? false : settings.usesWorktree)
        guard case .started(let id) = try await client.ask(.start(new)) else { return }
        try await finish(id, words, client, after: 1)
    }

    static func send(_ words: CommandWords, _ client: HostClient) async throws {
        try words.check(allows: ["json", "wait", "now"])
        var words = words
        let thread = try await client.find(words.next("a thread's ID"))
        let before = try await client.read(thread.id).lastSequence
        _ = try await client.ask(.send(thread.id, ThreadMessage(text: words.rest("a message")), now: words.has("now")))
        try await finish(thread.id, words, client, after: before)
    }

    static func answer(_ words: CommandWords, _ client: HostClient) async throws {
        try words.check(allows: ["json", "wait", "text"])
        var words = words
        let thread = try await client.find(words.next("a thread's ID"))
        let state = try await client.read(thread.id)
        guard let request = state.requests.first else {
            throw CommandProblem("This thread is not waiting for an answer.")
        }
        let answer: RequestAnswer
        if let text = words.option("text") {
            answer = RequestAnswer(text: text)
        } else {
            let word = try words.next("an answer")
            let numbered = Int(word).flatMap {
                request.choices.indices.contains($0 - 1) ? request.choices[$0 - 1] : nil
            }
            guard let choice = request.choices.first(where: { $0.id == word }) ?? numbered else {
                throw CommandProblem(
                    "\(word) is not one of the answers. See: understory show \(ThreadPrinter.shortID(thread.id))")
            }
            answer = RequestAnswer(choice: choice.id)
        }
        _ = try await client.ask(.answer(thread.id, request: request.id, answer))
        try await finish(thread.id, words, client, after: state.lastSequence + 1)
    }

    static func stop(_ words: CommandWords, _ client: HostClient) async throws {
        try words.check(allows: [])
        var words = words
        let thread = try await client.find(words.next("a thread's ID"))
        _ = try await client.ask(.stop(thread.id))
        print("Stopping \(thread.title).")
    }

    private static func finish(_ id: ThreadID, _ words: CommandWords, _ client: HostClient, after sequence: Int)
        async throws
    {
        guard words.has("wait") else {
            print(
                words.has("json")
                    ? try ThreadPrinter.json(["thread": id.description]) : "Thread \(ThreadPrinter.shortID(id))")
            return
        }
        let state = try await client.read(id, waits: true, after: sequence)
        print(words.has("json") ? try ThreadPrinter.json(state) : ThreadPrinter.thread(state))
    }

    private static func show(_ id: ThreadID, _ words: CommandWords, _ client: HostClient) async throws {
        let state = try await client.read(id, waits: words.has("wait"))
        print(words.has("json") ? try ThreadPrinter.json(state) : ThreadPrinter.thread(state))
    }

    /// The project named, or the folder the command was run in. Added if it is new.
    private static func project(_ folder: String?, _ client: HostClient) async throws -> Project.ID {
        let here = FileManager.default.currentDirectoryPath
        let known = await client.projects
        if let folder, let project = known.first(where: { $0.name == folder || $0.id == folder }) { return project.id }
        let place = URL(filePath: folder ?? here, relativeTo: URL(filePath: here, directoryHint: .isDirectory))
            .standardizedFileURL
        var path = place.path(percentEncoded: false)
        if path.count > 1, path.hasSuffix("/") { path.removeLast() }
        if !known.contains(where: { $0.id == path }) { _ = try await client.ask(.addProject(folder: path)) }
        return path
    }
}
