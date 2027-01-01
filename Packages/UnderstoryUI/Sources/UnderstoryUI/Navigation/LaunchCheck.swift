// Lets a finished build prove itself: opens threads, plays the practice lesson, writes how it went, and quits.
import Foundation
import UnderstoryKit

public enum LaunchCheck {
    static func isAsked(_ arguments: [String]) -> Bool {
        arguments.contains("--practice-check") || arguments.contains("--remove-host")
    }

    /// `--practice-check` plays it inside the app. With `--connect <address>` it plays on that computer.
    /// `--remove-host` takes the Mac app's background host away, for a clean uninstall.
    public static func run(_ model: HostModel, _ arguments: [String] = CommandLine.arguments) async {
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
        let place = option("--report")
        keepTime(place)
        var report: PracticeReport
        if let host = option("--connect").flatMap(FoundHost.init(typed:)) {
            let computer = PairedComputer(asking: host, deviceName: ThisDevice.name)
            report = await PracticeCheck.run(over: HostConnection(computer, open: NetworkChannel.open))
        } else {
            let problem = await WindowCheck.run(model)
            report = await inside()
            if let problem { (report.isFinished, report.problem) = (false, problem) }
        }
        report.platform = ThisDevice.name
        report.keepsComputers = ComputerStore.standard.canKeep()
        finish(report, place)
    }

    /// Ends a check that hangs. It runs apart from the window, so a frozen window cannot stop it.
    private static func keepTime(_ place: String?) {
        Thread.detachNewThread {
            Thread.sleep(forTimeInterval: 100)
            var report = PracticeReport()
            report.problem = "The app froze."
            finish(report, place)
        }
    }

    private nonisolated static func finish(_ report: PracticeReport, _ place: String?) -> Never {
        do {
            let data = try JSONEncoder().encode(report)
            // A phone has no output anyone can read, so it leaves a file in its own documents.
            if let place {
                try data.write(to: .documentsDirectory.appending(path: place), options: .atomic)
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
