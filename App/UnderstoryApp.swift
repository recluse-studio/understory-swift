// Opens the Understory app on Mac, iPhone and iPad.
import SwiftUI
import UnderstoryUI

@main
struct UnderstoryApp: App {
    @State private var model: HostModel
    private let notices: NeedsYouNotice
    @Environment(\.scenePhase) private var phase
    @State private var wasAway = false

    init() {
        let model = AppLaunch.model()
        let notices = NeedsYouNotice { model.opening = $0 }
        model.onNotice = notices.send
        model.onAsking = notices.sendAsking
        _model = State(initialValue: model)
        self.notices = notices
    }

    var body: some Scene {
        WindowGroup("Understory", id: "main") {
            MainWindow(model: model).task {
                await AppLaunch.removeHostIfAsked()
                model.start()
            }
        }
        .commands { AppMenus() }
        // A phone drops its connections in the background, so it tries again at once on return.
        .onChange(of: phase) {
            if phase == .background { wasAway = true }
            guard phase == .active, wasAway else { return }
            wasAway = false
            model.reconnect()
        }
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
        #if os(macOS)
            Settings { SettingsPage(model: model).frame(minWidth: 560, minHeight: 640, idealHeight: 820) }
            Window("About Understory", id: "about") { AboutView() }
                .windowResizability(.contentSize)
                .commandsRemoved()
        #endif
    }
}
