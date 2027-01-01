// Puts the app on a paired iPhone or iPad and opens it there.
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

    /// Opens the app as a person would, and looks again after five seconds.
    func staysOpen() throws -> Bool {
        try Shell.run([
            "xcrun", "devicectl", "device", "process", "launch", "--terminate-existing", "--device", id,
            SignedBuild.bundleID,
        ])
        Thread.sleep(forTimeInterval: 5)
        return try Shell.run(["xcrun", "devicectl", "device", "info", "processes", "--device", id])
            .contains("/Understory.app/")
    }
}
