// Carries out the commands that let in, list and remove devices.
import Foundation
import UnderstoryHost
import UnderstoryKit

enum DeviceCommands {
    private static let patience: Duration = .seconds(120)

    /// Opens this computer to other devices and lets in the next one that asks.
    static func allow(_ words: CommandWords, _ client: HostClient) async throws {
        var words = words
        let name = words.words.isEmpty ? nil : try words.next("a device")
        try words.check(allows: [])
        guard case .settings(var settings) = try await client.ask(.readSettings),
            case .devices(let before) = try await client.ask(.readDevices)
        else { return }
        if !settings.allowsOtherDevices {
            settings.allowsOtherDevices = true
            _ = try await client.ask(.saveSettings(settings))
        }
        print("On your iPhone or iPad, open Understory and choose Connect a Computer. Waiting for two minutes.")
        let port = HostAddress.local()?.port ?? FoundHost.usualPort
        let ending = port == FoundHost.usualPort ? "" : ":\(port)"
        print("If this computer is not listed there, type: \(NetworkAddresses.current.first ?? "its address")\(ending)")
        fflush(nil)
        let deadline = ContinuousClock.now + patience
        while ContinuousClock.now < deadline {
            let asking = await client.asking.filter { name == nil || $0.name == name }
            guard asking.count < 2 else {
                let names = asking.map { "\($0.name) at \($0.address)" }.joined(separator: ", ")
                throw CommandProblem("More than one device is asking: \(names). Name one: understory allow <name>")
            }
            if let device = asking.first { _ = try await client.ask(.allow(device.id, true)) }
            // One of the person's own devices, known through Tailscale, is let in without asking.
            if case .devices(let now) = try await client.ask(.readDevices),
                let new = now.first(where: { device in !before.contains { $0.id == device.id } })
            {
                return print("\(new.name) is connected.")
            }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw CommandProblem("No device asked to connect.")
    }

    static func devices(_ words: CommandWords, _ client: HostClient) async throws {
        try words.check(allows: ["json", "revoke"])
        guard case .devices(let devices) = try await client.ask(.readDevices) else { return }
        if let name = words.option("revoke") {
            let found = devices.filter { $0.name == name || $0.id.uuidString.lowercased().hasPrefix(name.lowercased()) }
            guard found.count == 1, let device = found.first else {
                throw CommandProblem(
                    "\(found.isEmpty ? "No device is" : "More than one device is") called \(name). See: understory devices"
                )
            }
            _ = try await client.ask(.revoke(device: device.id))
            return print("\(device.name) can no longer connect.")
        }
        guard !words.has("json") else { return print(try ThreadPrinter.json(devices)) }
        guard !devices.isEmpty else { return print("No devices are connected yet. Let one in with: understory allow") }
        let rows = devices.map {
            [
                $0.name, String($0.id.uuidString.prefix(8)).lowercased(),
                $0.pairedAt.formatted(date: .abbreviated, time: .omitted),
            ]
        }
        print(ThreadPrinter.table([["DEVICE", "ID", "SINCE"]] + rows))
    }
}
