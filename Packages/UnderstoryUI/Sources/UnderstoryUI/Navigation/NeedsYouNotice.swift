// Sends one system notice when a thread needs a person, and opens that thread when it is chosen.
import UnderstoryKit
import UserNotifications

public final class NeedsYouNotice: NSObject, UNUserNotificationCenterDelegate {
    /// Whether this device sends notices at all. On until a person turns it off.
    static let settingKey = "notifiesWhenNeeded"
    static var isOn: Bool { UserDefaults.standard.object(forKey: settingKey) as? Bool ?? true }

    private let open: (ThreadRef) -> Void

    public init(open: @escaping (ThreadRef) -> Void) {
        self.open = open
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    /// The first notice asks for permission, so the question comes when its reason is clear.
    public func send(_ notice: AttentionNotice, from computer: UUID) {
        guard Self.isOn else { return }
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = notice.title
            content.body = notice.text
            content.sound = .default
            content.threadIdentifier = notice.thread.description
            content.userInfo = ["computer": computer.uuidString, "thread": notice.thread.description]
            try? await center.add(UNNotificationRequest(identifier: notice.id, content: content, trigger: nil))
        }
    }

    /// Choosing it only opens the app, where the question is asked.
    public func sendAsking(_ device: AskingDevice, for computer: String) {
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = "\(device.name) wants to use \(computer)"
            content.body = "Open Understory to allow or decline it."
            try? await center.add(
                UNNotificationRequest(identifier: device.id.uuidString, content: content, trigger: nil))
        }
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    )
        async
    {
        let info = response.notification.request.content.userInfo
        guard let computer = (info["computer"] as? String).flatMap(UUID.init(uuidString:)),
            let thread = (info["thread"] as? String).flatMap(ThreadID.init)
        else { return }
        await choose(ThreadRef(computer: computer, thread: thread))
    }

    private func choose(_ ref: ThreadRef) { open(ref) }

    /// Shown in front of the app too, since the person may be reading another thread.
    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions { [.banner, .sound] }
}
