// Carries out the commands that pair, list and remove devices.
import Foundation
import UnderstoryKit

enum DeviceCommands {
    static func pair(_ words: CommandWords, _ client: HostClient) async throws {
        try words.check(allows: ["json"])
        guard case .settings(var settings) = try await client.ask(.readSettings) else { return }
        if !settings.allowsOtherDevices {
            settings.allowsOtherDevices = true
            _ = try await client.ask(.saveSettings(settings))
        }
        guard case .pairingCode(let code, let expires) = try await client.ask(.makePairingCode) else { return }
        guard !words.has("json") else {
            return print(try ThreadPrinter.json(["code": code, "expires": expires.formatted(.iso8601)]))
        }
        let square = QRCode(code)?.lines.joined(separator: "\n") ?? ""
        print(
            """
            On your iPhone or iPad, open Understory and choose Connect a Computer. Scan this, or type the code below.

            \(square)

            \(code)

            It works once, until \(expires.formatted(date: .omitted, time: .shortened)). Other devices are now allowed to connect.
            """)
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
        guard !devices.isEmpty else { return print("No devices are paired. Pair one with: understory pair") }
        let rows = devices.map {
            [
                $0.name, String($0.id.uuidString.prefix(8)).lowercased(),
                $0.pairedAt.formatted(date: .abbreviated, time: .omitted),
            ]
        }
        print(ThreadPrinter.table([["DEVICE", "ID", "PAIRED"]] + rows))
    }
}
