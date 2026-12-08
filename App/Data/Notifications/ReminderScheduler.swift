import Foundation
import UserNotifications

/// Schedules local reminders. Every category owns an identifier prefix and is
/// fully replaced on each reschedule, so changing a setting can never leave
/// duplicate or orphaned reminders behind.
///
/// All UserNotifications calls live in `nonisolated` helpers. Their
/// completion handlers run on a background queue, and a closure written
/// inside main-actor code inherits main-actor isolation, which Swift 6
/// enforces at runtime with a crash. Only Sendable values cross back.
struct ReminderScheduler: Sendable {
    private static let waterPrefix = "reminder.water."
    private static let streakPrefix = "reminder.streak."

    func requestPermission() async -> Bool {
        await Self.requestAuthorization()
    }

    func apply(_ settings: ReminderSettings, goalMetToday: Bool = false) async {
        await Self.removeAll(withPrefix: Self.waterPrefix)
        guard await Self.isAuthorized() else {
            await Self.removeAll(withPrefix: Self.streakPrefix)
            return
        }
        if settings.waterEnabled {
            for hour in Self.waterHours(settings) {
                await Self.add(
                    id: "\(Self.waterPrefix)\(hour)",
                    title: "Time for some water",
                    body: "A glass now keeps you on track for today's goal.",
                    components: DateComponents(hour: hour, minute: 0),
                    repeats: true
                )
            }
        }
        await updateStreak(settings, goalMetToday: goalMetToday)
    }

    /// The streak nudge is scheduled one day at a time for the coming week,
    /// so today's can be cancelled once the goal is met. A repeating trigger
    /// can't do that, and would nag people who are already done.
    func updateStreak(_ settings: ReminderSettings, goalMetToday: Bool, now: Date = .now, calendar: Calendar = .current) async {
        await Self.removeAll(withPrefix: Self.streakPrefix)
        guard settings.streakEnabled, await Self.isAuthorized() else { return }

        for fireDate in Self.streakDates(hour: settings.streakHour, goalMetToday: goalMetToday, now: now, calendar: calendar) {
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            await Self.add(
                id: "\(Self.streakPrefix)\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)",
                title: "Your streak is still open",
                body: "There's time left today to reach your step goal.",
                components: components,
                repeats: false
            )
        }
    }

    static func waterHours(_ settings: ReminderSettings) -> [Int] {
        let start = max(0, min(23, settings.waterWindowStartHour))
        let end = max(start, min(23, settings.waterWindowEndHour))
        let step = max(1, settings.waterIntervalHours)
        return Array(stride(from: start, through: end, by: step))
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

    // MARK: UserNotifications, nonisolated

    private nonisolated static func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                continuation.resume(returning: granted)
            }
        }
    }

    private nonisolated static func isAuthorized() async -> Bool {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional)
            }
        }
    }

    private nonisolated static func add(id: String, title: String, body: String, components: DateComponents, repeats: Bool) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            UNUserNotificationCenter.current().add(request) { _ in continuation.resume() }
        }
    }

    private nonisolated static func removeAll(withPrefix prefix: String) async {
        let ids: [String] = await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
                continuation.resume(returning: requests.map(\.identifier).filter { $0.hasPrefix(prefix) })
            }
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }
}
