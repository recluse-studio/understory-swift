// Decides who may use the host, and answers the requests that change who may.
import Foundation
import UnderstoryKit

public struct HostAccess: Sendable {
    public let identity: HostIdentity
    public let certificate: HostCertificate
    public let devices: PairedDevices
    let desk = PairingDesk()
    let revoked: @Sendable (UUID) async -> Void
    let address: @Sendable () async -> (addresses: [String], port: UInt16)

    public init(
        identity: HostIdentity, folder: URL, revoked: @escaping @Sendable (UUID) async -> Void,
        address: @escaping @Sendable () async -> (addresses: [String], port: UInt16)
    ) throws {
        self.identity = identity
        certificate = try HostCertificate(folder: folder)
        devices = try PairedDevices(folder: folder)
        self.revoked = revoked
        self.address = address
    }

    /// Nil for a request that is about threads. Only this computer may add or remove devices.
    func perform(_ request: HostRequest, for holder: PairedDevices.Holder?) async -> HostReply? {
        switch request {
        case .readDevices: return .devices(await devices.devices)
        case .makePairingCode, .revoke:
            guard holder == .thisComputer else { return .failed("Pair and remove devices on the computer itself.") }
            if case .revoke(let device) = request { return await revoke(device) }
            return await makePairingCode()
        default: return nil
        }
    }

    public func makePairingCode() async -> HostReply {
        let (addresses, port) = await address()
        guard !addresses.isEmpty else { return .failed("This computer has no network address. Join a network first.") }
        let (secret, expires) = await desk.open()
        let code = PairingCode(addresses: addresses, port: port, certificateMark: certificate.mark, secret: secret)
        return .pairingCode(code.text, expires: expires)
    }

    private func revoke(_ device: UUID) async -> HostReply {
        do { try await devices.revoke(device) } catch { return .failed("The device could not be removed: \(error)") }
        await revoked(device)
        return .done
    }
}
