import Foundation
import UserNotifications

/// Schedules local reminders. Every category owns an identifier prefix and is
/// fully replaced on each reschedule, so changing a setting can never leave
/// duplicate or orphaned reminders behind.
@MainActor
struct ReminderScheduler {
    private let center = UNUserNotificationCenter.current()
    private static let waterPrefix = "reminder.water."
    private static let streakPrefix = "reminder.streak."

    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                continuation.resume(returning: granted)
            }
        }
    }

    func apply(_ settings: ReminderSettings) async {
        await removeAll(withPrefix: Self.waterPrefix)
        await removeAll(withPrefix: Self.streakPrefix)
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return }

        if settings.waterEnabled {
            for hour in Self.waterHours(settings) {
                let content = UNMutableNotificationContent()
                content.title = "Time for some water"
                content.body = "A glass now keeps you on track for today's goal."
                content.sound = .default
                await add(id: "\(Self.waterPrefix)\(hour)", content: content, hour: hour)
            }
        }
        if settings.streakEnabled {
            let content = UNMutableNotificationContent()
            content.title = "Your streak is still open"
            content.body = "There's time left today to reach your step goal."
            await add(id: "\(Self.streakPrefix)\(settings.streakHour)", content: content, hour: settings.streakHour)
        }
    }

    static func waterHours(_ settings: ReminderSettings) -> [Int] {
        let start = max(0, min(23, settings.waterWindowStartHour))
        let end = max(start, min(23, settings.waterWindowEndHour))
        let step = max(1, settings.waterIntervalHours)
        return Array(stride(from: start, through: end, by: step))
    }

    private func add(id: String, content: UNNotificationContent, hour: Int) async {
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: 0), repeats: true)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            center.add(request) { _ in continuation.resume() }
        }
    }

    private func removeAll(withPrefix prefix: String) async {
        let ids = await pendingIdentifiers().filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    // UNUserNotificationCenter and its settings/request types aren't Sendable,
    // so Swift 6 rejects the async variants from the main actor. Every call
    // here uses the callback API and hands back only Sendable values.
    private func authorizationStatus() async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            center.getNotificationSettings { continuation.resume(returning: $0.authorizationStatus) }
        }
    }

    private func pendingIdentifiers() async -> [String] {
        await withCheckedContinuation { continuation in
            center.getPendingNotificationRequests { continuation.resume(returning: $0.map(\.identifier)) }
        }
    }
}
