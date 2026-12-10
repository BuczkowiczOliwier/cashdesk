import Foundation
import UserNotifications

/// Delivers the plan from `ReminderPlanner` through UserNotifications.
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    private var center: UNUserNotificationCenter { .current() }
    private var pendingReschedule: Task<Void, Never>?
    /// Typing a next step changes the schedule on every key press – wait for a pause first.
    static let debounce: Duration = .seconds(2)

    func registerAsDelegate() {
        center.delegate = self
    }

    // MARK: Permission

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    @discardableResult
    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    // MARK: Scheduling

    func reschedule(clients: [Client], morning: (hour: Int, minute: Int) = AppSettings.morningTime) {
        let plan = ReminderPlanner.plan(for: clients, morning: morning)
        pendingReschedule?.cancel()
        pendingReschedule = Task {
            try? await Task.sleep(for: Self.debounce)
            guard !Task.isCancelled, await authorizationStatus() == .authorized else { return }
            let pending = await center.pendingNotificationRequests()
            let ours = pending.map(\.identifier).filter { $0.hasPrefix(ReminderPlanner.identifierPrefix) }
            center.removePendingNotificationRequests(withIdentifiers: ours)

            for item in plan.items {
                let content = UNMutableNotificationContent()
                content.title = item.title
                content.body = item.body
                content.sound = .default
                let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                try? await center.add(UNNotificationRequest(identifier: item.identifier, content: content, trigger: trigger))
            }
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    /// Show reminders even while CashDesk is in front.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
