// Opens the Understory app on Mac, iPhone and iPad.
import SwiftUI
import UnderstoryUI

@main
struct UnderstoryApp: App {
    @State private var model = AppLaunch.model()

    var body: some Scene {
        WindowGroup("Understory", id: "main") {
            MainWindow(model: model).task { model.start() }
        }
        .commands { AppMenus() }
        #if os(macOS)
            .defaultSize(width: 1280, height: 800)
            .windowStyle(.hiddenTitleBar)
        #endif
        WindowGroup("Thread", for: ThreadRef.self) { $ref in
            MainWindow(model: model, opening: ref)
        }
        .commandsRemoved()
        #if os(macOS)
            .windowStyle(.hiddenTitleBar)
        #endif
    }
}
