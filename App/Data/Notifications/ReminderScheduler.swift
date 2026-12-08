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

    func apply(_ settings: ReminderSettings, goalMetToday: Bool = false) async {
        await removeAll(withPrefix: Self.waterPrefix)
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else {
            await removeAll(withPrefix: Self.streakPrefix)
            return
        }

        if settings.waterEnabled {
            for hour in Self.waterHours(settings) {
                let content = UNMutableNotificationContent()
                content.title = "Time for some water"
                content.body = "A glass now keeps you on track for today's goal."
                content.sound = .default
                await add(id: "\(Self.waterPrefix)\(hour)", content: content, hour: hour)
            }
        }
        await updateStreak(settings, goalMetToday: goalMetToday)
    }

    /// The streak nudge is scheduled one day at a time for the coming week,
    /// so today's can be cancelled once the goal is met. A repeating trigger
    /// can't do that, and would nag people who are already done.
    func updateStreak(_ settings: ReminderSettings, goalMetToday: Bool, now: Date = .now, calendar: Calendar = .current) async {
        await removeAll(withPrefix: Self.streakPrefix)
        guard settings.streakEnabled else { return }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return }

        for fireDate in Self.streakDates(hour: settings.streakHour, goalMetToday: goalMetToday, now: now, calendar: calendar) {
            let content = UNMutableNotificationContent()
            content.title = "Your streak is still open"
            content.body = "There's time left today to reach your step goal."
            content.sound = .default
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let id = "\(Self.streakPrefix)\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
            await add(id: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false))
        }
    }

    /// Next seven evenings at `hour`, skipping today when the goal is met or
    /// the hour has passed.
    static func streakDates(hour: Int, goalMetToday: Bool, now: Date, calendar: Calendar) -> [Date] {
        let today = calendar.startOfDay(for: now)
        return (0..<7).compactMap { offset -> Date? in
            if offset == 0 && goalMetToday { return nil }
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let fire = calendar.date(bySettingHour: max(0, min(23, hour)), minute: 0, second: 0, of: day),
                  fire > now else { return nil }
            return fire
        }
    }

    static func waterHours(_ settings: ReminderSettings) -> [Int] {
        let start = max(0, min(23, settings.waterWindowStartHour))
        let end = max(start, min(23, settings.waterWindowEndHour))
        let step = max(1, settings.waterIntervalHours)
        return Array(stride(from: start, through: end, by: step))
    }

    private func add(id: String, content: UNNotificationContent, hour: Int) async {
        await add(id: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: 0), repeats: true))
    }

    private func add(id: String, content: UNNotificationContent, trigger: UNNotificationTrigger) async {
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
