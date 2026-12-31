// Names every setting once, so the page and its limits are checked against the same words.
import PoiseKit
import UnderstoryKit

enum SettingsContent {
    enum NewThreads {
        static let agent = "Agent"
        static let permission = "Permission"
        static let place = "Work in"
    }
    enum Devices {
        static let allow = "Allow other devices"
        static let allowHint = "Paired devices on your network can use this computer."
        static let pair = "Pair a device"
        static let paired = "Paired devices"
    }
    enum Attention {
        static let notify = "Notify when a thread needs me"
        static let settle = "Settle finished threads after"
        static let awake = "Keep this computer awake while agents work"
    }

    static let budget = PoiseSettingsBudget(
        sections: [
            .init(
                title: "New threads",
                controls: [NewThreads.agent, NewThreads.permission, NewThreads.place].map { .init(label: $0) }),
            .init(
                title: "Devices",
                controls: [
                    .init(label: Devices.allow, hint: Devices.allowHint), .init(label: Devices.pair),
                    .init(label: Devices.paired),
                ]),
            .init(
                title: "Attention",
                controls: [Attention.notify, Attention.settle, Attention.awake].map { .init(label: $0) }),
        ], hasResetToDefaults: true)

    /// Hours before a finished thread leaves the list. Nil never does.
    static let settleChoices: [(hours: Int?, title: String)] = [
        (1, "An hour"), (24, "A day"), (72, "3 days"), (168, "A week"), (nil, "Never"),
    ]
}
