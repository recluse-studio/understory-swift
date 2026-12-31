// Fits controls to the device: larger targets for a finger, exact ones for a pointer.
import PoiseKit
import SwiftUI

enum ThisDevice {
    #if os(macOS)
        static let isTouch = false
        static let name = "Mac"
    #else
        static let isTouch = true
        static var name: String { UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone" }
    #endif

    static let target = isTouch ? PoiseSpacing.touch : PoiseSpacing.control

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
