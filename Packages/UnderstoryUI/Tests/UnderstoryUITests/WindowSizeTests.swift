// Proves that text which will not be cut cannot make the window taller than the screen.
import SwiftUI
import Testing

@testable import UnderstoryUI

extension WindowTests {
    @MainActor
    struct WindowSizeTests {
        @Test func firstScreenFitsASmallWindow() {
            let drafts = DraftStore(file: FileManager.default.temporaryDirectory.appending(path: "size-\(UUID())"))
            let window = NSHostingController(rootView: MainWindow(model: HostModel(computers: [], drafts: drafts)))
            let least = window.sizeThatFits(in: .zero)
            #expect(least.width <= 760 && least.height <= 560, "It needs \(least)")
        }
    }
}
