// Answers questions about paired devices with pretend ones, so pairing can be shown without a network.
import Foundation

actor PracticePairing {
    private var devices: [PairedDevice]
    private let expires: Date

    init() {
        let now = HeldClock().now
        expires = now + 600
        devices = ["Harbour iPad": 9.0, "Pocket iPhone": 2.0].sorted { $0.key < $1.key }.map { name, days in
            PairedDevice(id: UUID(), name: name, pairedAt: now - days * 86400)
        }
    }

    /// Nil for anything that is not about devices.
    func answer(_ request: HostRequest) -> HostReply? {
        switch request {
        case .readDevices: return .devices(devices)
        case .makePairingCode:
            let code = PairingCode(
                addresses: ["192.0.2.7"], port: 41414,
                certificateMark: Data(repeating: 7, count: PairingCode.markLength),
                secret: Data(repeating: 9, count: PairingCode.secretLength))
            return .pairingCode(code.text, expires: expires)
        case .revoke(let id):
            devices.removeAll { $0.id == id }
            return .done
        default: return nil
        }
    }
}
