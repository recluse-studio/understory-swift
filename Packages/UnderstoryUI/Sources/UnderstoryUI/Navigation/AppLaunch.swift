// Decides what the app connects to when it opens.
import Foundation
import UnderstoryKit

public enum AppLaunch {
    public static func model() -> HostModel {
        HostModel(
            computers: local.map { [$0] } ?? [], drafts: .standard, store: .standard,
            finder: ComputerFinder(), greets: true)
    }

    /// `--remove-host` takes the Mac app's background host away and quits, for a clean uninstall.
    public static func removeHostIfAsked() async {
        #if os(macOS)
            guard CommandLine.arguments.contains("--remove-host") else { return }
            do { try await BundledHost.remove() } catch {
                print("The host could not be removed: \(error)")
                exit(1)
            }
            exit(0)
        #endif
    }

    /// The computer this app runs on. An iPhone or iPad runs no agents, so it has none.
    private static var local: ComputerModel? {
        #if os(macOS)
            // The App Store edition holds no helper, so it connects to other computers only.
            guard BundledHost.isBundled || HostAddress.local() != nil else { return nil }
            let name = Host.current().localizedName ?? "This Mac"
            let place = PairedComputer(
                id: HostAddress.thisComputer, name: name, addresses: [], port: 0, certificateMark: Data(),
                credential: .token(""))
            return ComputerModel(
                place, isThisComputer: true,
                locate: {
                    guard let running = HostAddress.local() else {
                        try await BundledHost.start()
                        throw ConnectionError.closed
                    }
                    return running
                })
        #else
            return nil
        #endif
    }
}
