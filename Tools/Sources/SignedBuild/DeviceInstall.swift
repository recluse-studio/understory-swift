// Puts the app on a paired iPhone or iPad, runs it there, and brings back what it wrote.
import Foundation

struct DeviceInstall {
    let name: String
    let id: String

    static let iPhone = DeviceInstall(name: "iPhone", id: "00008150-001134963CC0C01C")
    static let iPad = DeviceInstall(name: "iPad", id: "00008132-0005498221FA401C")

    func install(_ app: URL) throws {
        try Shell.run(
            ["xcrun", "devicectl", "device", "install", "app", "--device", id, app.path(percentEncoded: false)])
    }

    /// Runs the check and waits for the app to quit. The report is named for this run, so an old one is never read.
    func check(_ arguments: [String] = []) throws -> CheckReport {
        let report = "check-\(UUID()).json"
        try Shell.run(
            [
                "xcrun", "devicectl", "device", "process", "launch", "--console", "--terminate-existing", "--device",
                id, SignedBuild.bundleID, "--practice-check", "--report", report,
            ] + arguments)
        let copy = FileManager.default.temporaryDirectory.appending(path: report)
        defer { try? FileManager.default.removeItem(at: copy) }
        try Shell.run([
            "xcrun", "devicectl", "device", "copy", "from", "--device", id, "--domain-type", "appDataContainer",
            "--domain-identifier", SignedBuild.bundleID, "--source", "Documents/\(report)", "--destination",
            copy.path(percentEncoded: false),
        ])
        return try JSONDecoder().decode(CheckReport.self, from: Data(contentsOf: copy))
    }
}
