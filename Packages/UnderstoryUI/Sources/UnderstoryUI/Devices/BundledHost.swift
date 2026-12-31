// Starts the program inside the Mac app that runs agents, and keeps it running after the app closes.
#if os(macOS)
    import Foundation
    import ServiceManagement

    enum BundledHost {
        private static let plist = "studio.recluse.understory.host.plist"

        static var isBundled: Bool {
            let file = Bundle.main.bundleURL.appending(path: "Contents/Library/LaunchAgents/\(plist)")
            return FileManager.default.fileExists(atPath: file.path(percentEncoded: false))
        }

        /// The system says so when it is added, and a person can turn it off there.
        static func start() throws {
            let host = SMAppService.agent(plistName: plist)
            guard isBundled, host.status != .enabled, host.status != .requiresApproval else { return }
            try host.register()
        }

        /// Stops it and takes it off this Mac's login items. Threads stay where they are.
        static func remove() async throws { try await SMAppService.agent(plistName: plist).unregister() }
    }
#endif
