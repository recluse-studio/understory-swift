// Puts the things a person does most in the menu bar, with the shortcuts a Mac already uses.
import SwiftUI
import UnderstoryUI

struct AppMenus: Commands {
    @FocusedValue(\.chosenThread) private var chosenThread
    @FocusedValue(\.connectComputer) private var connectComputer
    @FocusedValue(\.threadActions) private var actions
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New Thread") { chosenThread?.wrappedValue = nil }.keyboardShortcut("n").disabled(
                chosenThread == nil)
            Button("New Window") { openWindow(id: "main") }.keyboardShortcut("n", modifiers: [.command, .option])
            Button("Connect a Computer") { connectComputer?() }.disabled(connectComputer == nil)
        }
        CommandGroup(replacing: .appInfo) { Button("About Understory") { openWindow(id: "about") } }
        CommandGroup(after: .textEditing) {
            Button("Find in Thread") { actions?.find() }.keyboardShortcut("f").disabled(actions == nil)
        }
        CommandMenu("Thread") {
            Button("Stop This Turn") { actions?.stop() }.keyboardShortcut(".").disabled(actions?.isWorking != true)
            Button(actions?.isSettled == true ? "Reopen Thread" : "Settle Thread") { actions?.settle() }
                .keyboardShortcut("k", modifiers: [.command, .shift]).disabled(actions == nil)
        }
        SidebarCommands()
    }
}
