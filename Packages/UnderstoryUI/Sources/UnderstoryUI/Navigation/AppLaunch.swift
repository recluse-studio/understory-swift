// Decides what the app connects to when it opens: practice when asked for, otherwise real computers.
import Foundation
import UnderstoryKit

public enum AppLaunch {
    /// `--practice <scene>` opens a pretend computer with nothing real behind it.
    public static func model(_ arguments: [String] = CommandLine.arguments) -> HostModel {
        guard let place = arguments.firstIndex(of: "--practice"),
            let scene = arguments.dropFirst(place + 1).first.flatMap(PracticeScene.init(rawValue:))
        else { return HostModel(computers: [], drafts: .standard) }
        let folder = FileManager.default.temporaryDirectory.appending(path: "understory-practice-\(UUID())")
        let drafts = DraftStore(file: folder.appending(path: "drafts.json"))
        return HostModel(computers: [practice(scene, in: folder)], drafts: drafts)
    }

    static func practice(_ scene: PracticeScene, in folder: URL, pace: Duration = .zero) -> ComputerModel {
        let host = Task {
            let host = try await PracticeHost(folder: folder, pace: pace)
            try await host.play(scene)
            return host
        }
        return ComputerModel(PracticeLine.computer) { _ in PracticeLine(try await host.value.supervisor) }
    }
}
