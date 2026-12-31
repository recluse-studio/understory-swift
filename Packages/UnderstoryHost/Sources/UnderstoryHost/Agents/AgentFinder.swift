// Finds which agents are installed and signed in, and their models, without starting a conversation.
import Foundation
import UnderstoryKit

public struct AgentFinder: Sendable {
    private let environment: AgentEnvironment
    private static let efforts = ["low", "medium", "high", "xhigh", "max"]

    public init(environment: AgentEnvironment) { self.environment = environment }

    public func look() async -> [AgentReport] {
        let codex = CodexAgent(environment: environment)
        let claude = ClaudeAgent(environment: environment)
        async let claudeReport = report(
            claude, "claude", install: "curl -fsSL https://claude.ai/install.sh | bash", signIn: ClaudeEvents.signIn,
            isSignedIn: { await run("claude", ["auth", "status"])?.contains("\"loggedIn\": true") ?? true },
            models: { claudeModels })
        async let codexReport = report(
            codex, "codex", install: "npm install -g @openai/codex", signIn: CodexEvents.signIn,
            isSignedIn: { await run("codex", ["login", "status"])?.contains("Logged in") ?? true },
            models: { await codexModels() })
        async let antigravityReport = report(ProtocolAgent.antigravity(environment)) {
            Self.joinEfforts(await run("agy", ["models"]) ?? "")
        }
        async let openCodeReport = report(ProtocolAgent.openCode(environment)) {
            (await run("opencode", ["models"]) ?? "").split(separator: "\n").map(String.init)
                .filter { $0.contains("/") && !$0.contains(" ") }.map { .init(id: $0, title: $0) }
        }
        return await [claudeReport, codexReport, antigravityReport, openCodeReport]
    }

    private func report(_ agent: ProtocolAgent, models: @Sendable () async -> [AgentReport.Model]) async -> AgentReport
    {
        let facts = agent.description
        var report = await report(
            agent, facts.program, install: facts.install, signIn: facts.signIn, isSignedIn: { true }, models: models)
        if report.fix == nil, report.models.isEmpty { report.fix = facts.signIn }
        return report
    }

    private func report(
        _ agent: any CodingAgent, _ program: String, install: String, signIn: String,
        isSignedIn: @Sendable () async -> Bool, models: @Sendable () async -> [AgentReport.Model]
    ) async -> AgentReport {
        var report = AgentReport(id: agent.id, name: agent.name, abilities: agent.abilities)
        guard environment.find(program) != nil else {
            report.fix = install
            return report
        }
        async let version = run(program, ["--version"])
        guard await isSignedIn() else {
            report.fix = signIn
            return report
        }
        report.models = await models()
        report.version = await version?.split { !$0.isNumber && $0 != "." }.first.map(String.init)
        return report
    }

    /// Claude Code's own short names, which always mean its newest models.
    private var claudeModels: [AgentReport.Model] {
        ["fable", "opus", "sonnet", "haiku"].map { .init(id: $0, title: $0.capitalized, efforts: Self.efforts) }
    }

    private func codexModels() async -> [AgentReport.Model] {
        guard let path = environment.find("codex"),
            let process = try? ChildProcess(path, ["app-server"], folder: "/", environment: environment.variables)
        else { return [] }
        let channel = JSONRPCChannel(process, sendsVersion: false)
        let limit = Task {
            try await Task.sleep(for: .seconds(20))
            await channel.end()
        }
        defer { limit.cancel() }
        _ = try? await channel.ask("initialize", CodexWire.hello)
        try? await channel.tell("initialized")
        let answer = try? await channel.ask("model/list", [:])
        await channel.end()
        return (answer?["data"].list ?? []).filter { !$0["hidden"].isTrue }.compactMap { model in
            guard let id = model["model"].string else { return nil }
            let efforts = model["supportedReasoningEfforts"].list.compactMap(\.["reasoningEffort"].string)
            return .init(id: id, title: model["displayName"].string ?? id, efforts: efforts)
        }
    }

    /// Antigravity lists each effort as a model of its own. Join them back together.
    static func joinEfforts(_ list: String) -> [AgentReport.Model] {
        var models: [AgentReport.Model] = []
        for line in list.split(separator: "\n") {
            let parts = line.split(separator: "\t").map(String.init)
            guard parts.count == 2 else { continue }
            let effort = efforts.first { parts[0].hasSuffix("-\($0)") }
            let id = effort.map { String(parts[0].dropLast($0.count + 1)) } ?? parts[0]
            let title =
                effort == nil ? parts[1] : String(parts[1].prefix { $0 != "(" }).trimmingCharacters(in: .whitespaces)
            let known = models.firstIndex { $0.id == id }
            let found = (known.map { models[$0].efforts } ?? []) + [effort].compactMap(\.self)
            let model = AgentReport.Model(id: id, title: title, efforts: efforts.filter(found.contains))
            if let known { models[known] = model } else { models.append(model) }
        }
        return models
    }

    /// What a program prints, or nil if it takes more than twenty seconds.
    private func run(_ program: String, _ arguments: [String]) async -> String? {
        guard let path = environment.find(program),
            let process = try? ChildProcess(path, arguments, folder: "/", environment: environment.variables)
        else { return nil }
        await process.closeInput()
        let limit = Task {
            try await Task.sleep(for: .seconds(20))
            await process.end()
            return true
        }
        var lines: [String] = []
        while let line = await process.nextLine() { lines.append(line) }
        let errors = await process.result().errors
        limit.cancel()
        let isLate = (try? await limit.value) ?? false
        return isLate ? nil : (lines + [errors]).joined(separator: "\n")
    }
}
