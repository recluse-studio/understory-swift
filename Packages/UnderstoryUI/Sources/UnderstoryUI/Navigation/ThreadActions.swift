// Lets the menu bar act on the thread in the front window.
import SwiftUI

public struct ThreadActions {
    public let isSettled: Bool
    public let isWorking: Bool
    public let find: () -> Void
    public let settle: () -> Void
    public let stop: () -> Void
}

extension FocusedValues {
    /// The thread the front window shows, or nil when it is starting a new one.
    @Entry public var chosenThread: Binding<ThreadRef?>?
    @Entry public var threadActions: ThreadActions?
    @Entry public var connectComputer: (() -> Void)?
}
