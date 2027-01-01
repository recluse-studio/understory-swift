// Decides what the app connects to when it opens: practice when asked for, otherwise real computers.
import Foundation
import UnderstoryKit

public enum AppLaunch {
    /// `--practice <scene>` opens a pretend computer with nothing real behind it.
    public static func model(_ arguments: [String] = CommandLine.arguments) -> HostModel {
        if let place = arguments.firstIndex(of: "--practice"),
            let scene = arguments.dropFirst(place + 1).first.flatMap(PracticeScene.init(rawValue:))
        {
            return HostModel(computers: [practice(scene)], drafts: DraftStore(file: temporary("drafts.json")))
        }
        // A check never starts or changes the real host.
        if LaunchCheck.isAsked(arguments) {
            let isPlaying = arguments.contains("--practice-check")
            return HostModel(
                computers: isPlaying ? [practice(.sixThreads)] : [], drafts: DraftStore(file: temporary("drafts.json")))
        }
        return HostModel(
            computers: local.map { [$0] } ?? [], drafts: .standard, store: .standard,
            finder: ComputerFinder(), greets: true)
    }

    /// The computer this app runs on. An iPhone or iPad runs no agents, so it has none.
    private static var local: ComputerModel? {
        #if os(macOS)
            // The App Store edition holds no helper, so it connects to other computers only.
            guard BundledHost.isBundled || HostAddress.local() != nil else { return nil }
            let name = Host.current().localizedName ?? "This Mac"
            let place = PairedComputer(
                id: HostAddress.thisComputer, name: name, addresses: [], port: 0, certificateMark: Data(),
                credential: .token(""))
            return ComputerModel(
                place, isThisComputer: true,
                locate: {
                    guard let running = HostAddress.local() else {
                        try await BundledHost.start()
                        throw ConnectionError.closed
                    }
                    return running
                })
        #else
            return nil
        #endif
    }

    static func practice(_ scene: PracticeScene, pace: Duration = .zero) -> ComputerModel {
        let host = Task {
            let host = try await PracticeHost(folder: temporary("practice"), pace: pace)
            try await host.play(scene)
            return host
        }
        let line = PracticeCall(ends: scene == .offline)
        return ComputerModel(PracticeLine.computer) { _ in
            try await line.open(host.value.supervisor, isAsked: scene == .pairing)
        }
    }

    private nonisolated static func temporary(_ name: String) -> URL {
        FileManager.default.temporaryDirectory.appending(path: "understory-\(UUID())/\(name)")
    }
}

/// Opens practice lines. The offline scene answers once, then never again.
private actor PracticeCall {
    private let ends: Bool
    private var hasAnswered = false

    init(ends: Bool) { self.ends = ends }

    func open(_ supervisor: ThreadSupervisor, isAsked: Bool) throws -> PracticeLine {
        guard !ends || !hasAnswered else { throw ConnectionError.closed }
        hasAnswered = true
        let line = PracticeLine(supervisor, isAsked: isAsked)
        if ends {
            Task {
                try await Task.sleep(for: .milliseconds(400))
                await line.close()
            }
        }
        return line
    }
}
