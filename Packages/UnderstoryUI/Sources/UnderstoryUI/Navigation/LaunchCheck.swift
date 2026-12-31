// Lets a finished build prove itself: plays the practice lesson, writes down how it went, and quits.
import Foundation
import UnderstoryKit

public enum LaunchCheck {
    static func isAsked(_ arguments: [String]) -> Bool {
        arguments.contains("--practice-check") || arguments.contains("--remove-host")
    }

    /// `--practice-check` plays it inside the app. With `--pair <code>` it plays on the computer that made the code.
    /// `--remove-host` takes the Mac app's background host away, for a clean uninstall.
    public static func run(_ arguments: [String] = CommandLine.arguments) async {
        guard isAsked(arguments) else { return }
        #if os(macOS)
            if arguments.contains("--remove-host") {
                do { try await BundledHost.remove() } catch {
                    print("The host could not be removed: \(error)")
                    exit(1)
                }
                exit(0)
            }
        #endif
        func option(_ name: String) -> String? {
            arguments.firstIndex(of: name).flatMap { arguments.dropFirst($0 + 1).first }
        }
        var report: PracticeReport
        if let code = option("--pair").flatMap(PairingCode.init(text:)) {
            let computer = PairedComputer(code, deviceName: ThisDevice.name)
            report = await PracticeCheck.run(over: HostConnection(computer, open: NetworkChannel.open))
        } else {
            report = await inside()
        }
        report.platform = ThisDevice.name
        report.keepsComputers = ComputerStore.standard.canKeep()
        do {
            let data = try JSONEncoder().encode(report)
            // A phone has no output anyone can read, so it leaves a file in its own documents.
            if let name = option("--report") {
                try data.write(to: .documentsDirectory.appending(path: name), options: .atomic)
            } else {
                FileHandle.standardOutput.write(data)
            }
        } catch {
            print("The report could not be written: \(error)")
            exit(1)
        }
        exit(report.isFinished ? 0 : 1)
    }

    private static func inside() async -> PracticeReport {
        let folder = FileManager.default.temporaryDirectory.appending(path: "understory-check-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            let practice = try await PracticeHost(folder: folder)
            return await PracticeCheck.run(
                over: HostConnection(PracticeLine.computer) { _ in PracticeLine(practice.supervisor) })
        } catch {
            var report = PracticeReport()
            report.problem = "\(error)"
            return report
        }
    }
}
