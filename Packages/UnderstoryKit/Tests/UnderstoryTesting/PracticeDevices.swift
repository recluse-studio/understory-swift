// Answers questions about connected devices with pretend ones, so connecting can be shown without a network.
import Foundation
import UnderstoryKit

actor PracticeDevices {
    private var devices: [PairedDevice]
    private(set) var asking: [AskingDevice]

    /// In the pairing scene, a pretend iPhone waits to be allowed.
    init(isAsked: Bool) {
        let now = HeldClock().now
        devices = ["Harbour iPad": 9.0, "Pocket iPhone": 2.0].sorted { $0.key < $1.key }.map { name, days in
            PairedDevice(id: UUID(), name: name, pairedAt: now - days * 86400)
        }
        asking = isAsked ? [AskingDevice(name: "Harbour iPhone", address: "192.0.2.7")] : []
    }

    /// Nil for anything that is not about devices.
    func answer(_ request: HostRequest) -> HostReply? {
        switch request {
        case .readDevices: return .devices(devices)
        case .allow(let id, let isAllowed):
            guard let device = asking.first(where: { $0.id == id }) else { return .done }
            asking.removeAll { $0.id == id }
            if isAllowed { devices.append(PairedDevice(id: id, name: device.name, pairedAt: HeldClock().now)) }
            return .done
        case .revoke(let id):
            devices.removeAll { $0.id == id }
            return .done
        default: return nil
        }
    }
}
