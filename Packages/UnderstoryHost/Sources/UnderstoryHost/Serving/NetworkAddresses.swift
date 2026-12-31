// Finds the addresses other devices can reach this computer at, with Tailscale's first.
import Foundation
import NIOCore

public enum NetworkAddresses {
    public static var current: [String] {
        let devices = (try? System.enumerateDevices()) ?? []
        let found = devices.compactMap { device -> String? in
            guard case .v4? = device.address, let address = device.address?.ipAddress else { return nil }
            return address.hasPrefix("127.") || address.hasPrefix("169.254.") ? nil : address
        }
        return found.filter(isTailscale) + found.filter { !isTailscale($0) }
    }

    /// Tailscale gives every machine an address from 100.64.0.0 to 100.127.255.255.
    static func isTailscale(_ address: String) -> Bool {
        let parts = address.split(separator: ".").compactMap { Int($0) }
        return parts.count == 4 && parts[0] == 100 && 64...127 ~= parts[1]
    }
}
