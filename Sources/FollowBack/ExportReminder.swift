import Foundation
import UserNotifications

/// Monthly notifications, scheduled a year ahead and replaced at each import.
@MainActor
enum ExportReminder {
    private static let identifiers = (1...12).map { "export-reminder-\($0)" }

    /// Notifications need an app bundle: calling the center from a bare binary crashes.
    private static var center: UNUserNotificationCenter? {
        Bundle.main.bundleURL.pathExtension == "app" ? .current() : nil
    }

    static func requestPermission() async -> Bool {
        guard let center else { return false }
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func schedule(_ dates: [Date]) async throws {
        guard let center else { return }
        cancel()
        for (identifier, date) in zip(identifiers, dates) {
            let content = UNMutableNotificationContent()
            content.title = "Il est temps de demander un nouvel export"
            content.body = "Importe-le dans FollowBack pour voir qui t'a suivi ou unfollow."
            content.sound = .default
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            try await center.add(UNNotificationRequest(
                identifier: identifier, content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
        }
    }

    static func cancel() {
        center?.removePendingNotificationRequests(withIdentifiers: identifiers)
    }
}
