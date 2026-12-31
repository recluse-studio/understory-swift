// Decides who may use the host, and answers the requests that change who may.
import Foundation
import UnderstoryKit

public struct HostAccess: Sendable {
    public let identity: HostIdentity
    public let certificate: HostCertificate
    public let devices: PairedDevices
    let waiting = WaitingDevices()
    let revoked: @Sendable (UUID) async -> Void
    /// Every address this host can be reached at now.
    let addresses: @Sendable () -> [String]
    /// Whether the device at the first address, which reached us at the second, is this person's own.
    let isMine: @Sendable (String, String) async -> Bool

    public init(
        identity: HostIdentity, folder: URL, revoked: @escaping @Sendable (UUID) async -> Void,
        addresses: @escaping @Sendable () -> [String],
        isMine: @escaping @Sendable (String, String) async -> Bool
    ) throws {
        self.identity = identity
        certificate = try HostCertificate(folder: folder)
        devices = try PairedDevices(folder: folder)
        self.revoked = revoked
        self.addresses = addresses
        self.isMine = isMine
    }

    /// Nil for a request that is about threads. Only this computer may add or remove devices.
    func perform(_ request: HostRequest, for holder: PairedDevices.Holder?) async -> HostReply? {
        switch request {
        case .readDevices: return .devices(await devices.devices)
        case .allow, .revoke:
            guard holder == .thisComputer else { return .failed("Allow and remove devices on the computer itself.") }
            if case .revoke(let device) = request { return await revoke(device) }
            guard case .allow(let device, let isAllowed) = request else { return nil }
            return await waiting.answer(device, isAllowed) ? .done : .failed("That device is no longer waiting.")
        default: return nil
        }
    }

    private func revoke(_ device: UUID) async -> HostReply {
        do { try await devices.revoke(device) } catch { return .failed("The device could not be removed: \(error)") }
        await revoked(device)
        return .done
    }
}
