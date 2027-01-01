// Looks on the local network for computers that run Understory, for as long as a list of them is on screen.
import Foundation
import Network
import Observation
import UnderstoryKit

@Observable
final class ComputerFinder {
    private(set) var found: [FoundHost]
    /// Set when the system does not let this app look.
    private(set) var isBlocked = false
    @ObservationIgnored private let looks: Bool
    @ObservationIgnored private var hasStopped = false
    @ObservationIgnored private var browser: NWBrowser?

    /// Looks on the real network.
    init() {
        found = []
        looks = true
    }

    /// Shows these and looks nowhere, for tests.
    init(showing found: [FoundHost]) {
        self.found = found
        looks = false
    }

    /// Runs until the view that asked goes away.
    func look() async {
        guard looks else { return }
        while !Task.isCancelled { await lookUntilStopped() }
    }

    /// The system stops a look when the app is left, so the next one begins afresh.
    private func lookUntilStopped() async {
        hasStopped = false
        let browser = NWBrowser(for: .bonjourWithTXTRecord(type: FoundHost.kind, domain: nil), using: .tcp)
        self.browser = browser
        browser.browseResultsChangedHandler = { [weak self] results, _ in
            let found = results.compactMap(Self.host)
            MainActor.assumeIsolated { self?.found = found.sorted { $0.name < $1.name } }
        }
        browser.stateUpdateHandler = { [weak self] state in
            let isWaiting = if case .waiting = state { true } else { false }
            let isOver = if case .failed = state { true } else { false }
            MainActor.assumeIsolated {
                self?.isBlocked = isWaiting
                if isOver { self?.hasStopped = true }
            }
        }
        browser.start(queue: .main)
        while !Task.isCancelled, !hasStopped { try? await Task.sleep(for: .seconds(1)) }
        browser.cancel()
    }

    private nonisolated static func host(_ result: NWBrowser.Result) -> FoundHost? {
        guard case .service(let name, _, _, _) = result.endpoint, case .bonjour(let record) = result.metadata
        else { return nil }
        return FoundHost(name: name, facts: record.dictionary)
    }
}
