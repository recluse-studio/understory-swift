// Names this computer as its owner does, never as a network or an internet provider does.
import Foundation

#if os(macOS)
    import SystemConfiguration
#endif

enum ComputerName {
    static var current: String {
        #if os(macOS)
            if let name = SCDynamicStoreCopyComputerName(nil, nil) as String?, !name.isEmpty { return name }
        #endif
        return short(ProcessInfo.processInfo.hostName)
    }

    /// The first part of a network name, such as "harbour" from "harbour.lan".
    static func short(_ networkName: String) -> String {
        networkName.split(separator: ".").first.map(String.init) ?? "This computer"
    }
}
