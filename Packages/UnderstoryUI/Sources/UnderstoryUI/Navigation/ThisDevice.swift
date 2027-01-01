// Fits controls to the device: larger targets for a finger, exact ones for a pointer.
import PoiseKit
import SwiftUI
import UnderstoryKit

enum ThisDevice {
    #if os(macOS)
        static let isTouch = false
        static let name = "Mac"
    #else
        static let isTouch = true
        static var name: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }
    #endif

    static let target = isTouch ? PoiseSpacing.touch : PoiseSpacing.control

    /// Whether Tailscale is on here, which shows as an address of its own.
    static var isOnTailscale: Bool {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0 else { return false }
        defer { freeifaddrs(list) }
        return sequence(first: list) { $0?.pointee.ifa_next }.prefix { $0 != nil }.contains { item in
            guard let address = item?.pointee.ifa_addr, address.pointee.sa_family == UInt8(AF_INET) else {
                return false
            }
            var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            getnameinfo(
                address, socklen_t(address.pointee.sa_len), &text, socklen_t(text.count), nil, 0, NI_NUMERICHOST)
            return TailscaleAddress.matches(String(decoding: text.prefix { $0 != 0 }.map(UInt8.init), as: UTF8.self))
        }
    }

    static func copy(_ text: String) {
        #if os(macOS)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
        #else
            UIPasteboard.general.string = text
        #endif
    }
}

extension ButtonStyle where Self == PoiseButtonStyle {
    static func understory(_ role: PoiseButtonRole = .secondary) -> PoiseButtonStyle {
        PoiseButtonStyle(role, touchTarget: ThisDevice.isTouch)
    }
}
