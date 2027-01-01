// Finds the addresses other devices can reach this computer at, with Tailscale's first.
import Foundation
import NIOCore
import UnderstoryKit

public enum NetworkAddresses {
    public static var current: [String] {
        let devices = (try? System.enumerateDevices()) ?? []
        let found = devices.compactMap { device -> String? in
            guard case .v4? = device.address, let address = device.address?.ipAddress else { return nil }
            return address.hasPrefix("127.") || address.hasPrefix("169.254.") ? nil : address
        }
        return found.filter(TailscaleAddress.matches) + found.filter { !TailscaleAddress.matches($0) }
    }
}
