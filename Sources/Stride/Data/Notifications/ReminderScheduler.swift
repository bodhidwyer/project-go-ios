import Foundation
import UserNotifications
import ProjectGoKit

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
    private static let sleepPrefix = "reminder.sleep."
    private static let snoozeID = "reminder.water.snooze"
    /// One-off water reminders scheduled around calendar events. The rest of
    /// the 64-request limit goes to streak (7), wind-down (1) and snooze (1).
    static let oneOffWaterBudget = 48

    func requestPermission() async -> Bool {
        await Self.requestAuthorization()
    }

    func apply(_ settings: ReminderSettings, goalMetToday: Bool = false) async {
        await Self.removeAll(withPrefix: Self.waterPrefix)
        await Self.removeAll(withPrefix: Self.sleepPrefix)
        guard await Self.isAuthorized() else {
            await Self.removeAll(withPrefix: Self.streakPrefix)
            return
        }
        if settings.waterEnabled, settings.waterPausedOn != DayKey(.now) {
            let reminderBody = settings.waterReminderMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "A glass now keeps you on track for today's goal."
                : settings.waterReminderMessage
            let now = Date.now
            let calendar = Calendar.current
            let rangeEnd = calendar.date(byAdding: .day, value: 8, to: now) ?? now.addingTimeInterval(8 * 86_400)
            let busy = settings.pauseWaterDuringCalendarEvents
                ? await CalendarReminderProvider.shared.busyIntervals(from: now, through: rangeEnd)
                : nil
            if settings.pauseWaterDuringCalendarEvents {
                if let busy {
                    let snoozedUntil = Self.snoozeDate(settings)
                    // iOS keeps only the 64 soonest pending requests per app.
                    // Leave room for the streak, wind-down and snooze ones.
                    var budget = Self.oneOffWaterBudget
                    days: for dayOffset in 0..<8 {
                        guard let date = calendar.date(byAdding: .day, value: dayOffset, to: calendar.startOfDay(for: now)) else { continue }
                        let day = DayKey(date, calendar: calendar)
                        for hour in Self.waterHours(settings, now: now, calendar: calendar) {
                            guard let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: date), fire > now,
                                  snoozedUntil.map({ fire > $0 }) ?? true,
                                  !busy.contains(where: { $0.start < fire.addingTimeInterval(3_600) && $0.end > fire }) else { continue }
                            guard budget > 0 else { break days }
                            budget -= 1
                            await Self.addAtDate(
                                id: "\(Self.waterPrefix)\(day.description).\(hour)",
                                title: "Time for some water",
                                body: reminderBody,
                                date: fire,
                                soundEnabled: settings.waterSoundEnabled
                            )
                        }
                    }
                } else {
                    await addRepeatingWater(settings, body: reminderBody)
                }
            } else {
                await addRepeatingWater(settings, body: reminderBody)
            }
            if let until = Self.snoozeDate(settings), until > .now,
               busy.map({ intervals in !intervals.contains(where: { $0.start < until.addingTimeInterval(3_600) && $0.end > until }) }) ?? true {
                await Self.addAtDate(
                    id: Self.snoozeID,
                    title: "Water reminder",
                    body: settings.waterReminderMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? "Here's your snoozed reminder to have some water."
                        : settings.waterReminderMessage,
                    date: until,
                    soundEnabled: settings.waterSoundEnabled
                )
            }
        } else {
            await Self.removeAll(withPrefix: Self.snoozeID)
        }
        if settings.sleepRoutineEnabled {
            let bedtime = max(0, min(23, settings.sleepBedtimeHour)) * 60 + max(0, min(59, settings.sleepBedtimeMinute))
            let reminder = (bedtime - max(0, min(180, settings.windDownMinutes)) + 1_440) % 1_440
            let hour = reminder / 60
            if !Self.isQuiet(hour, start: settings.quietHoursStartHour, end: settings.quietHoursEndHour) {
                await Self.add(
                    id: "\(Self.sleepPrefix)wind-down",
                    title: "Time to wind down",
                    body: "Start your wind-down routine for the bedtime you chose.",
                    components: DateComponents(hour: hour, minute: reminder % 60),
                    repeats: true
                )
            }
        }
        await updateStreak(settings, goalMetToday: goalMetToday)
    }

    private func addRepeatingWater(_ settings: ReminderSettings, body: String) async {
        for hour in Self.waterHours(settings) {
            await Self.add(
                id: "\(Self.waterPrefix)\(hour)",
                title: "Time for some water",
                body: body,
                components: DateComponents(hour: hour, minute: 0),
                repeats: true,
                soundEnabled: settings.waterSoundEnabled
            )
        }
    }

    /// The streak nudge is scheduled one day at a time for the coming week,
    /// so today's can be cancelled once the goal is met. A repeating trigger
    /// can't do that, and would nag people who are already done.
    func updateStreak(_ settings: ReminderSettings, goalMetToday: Bool, now: Date = .now, calendar: Calendar = .current) async {
        await Self.removeAll(withPrefix: Self.streakPrefix)
        guard settings.streakEnabled, await Self.isAuthorized() else { return }

        for fireDate in Self.streakDates(
            hour: settings.streakHour,
            goalMetToday: goalMetToday,
            now: now,
            calendar: calendar,
            quietStart: settings.quietHoursStartHour,
            quietEnd: settings.quietHoursEndHour
        ) {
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

    static func waterHours(_ settings: ReminderSettings, now: Date = .now, calendar: Calendar = .current) -> [Int] {
        let start = max(0, min(23, settings.waterWindowStartHour))
        let end = max(start, min(23, settings.waterWindowEndHour))
        let step = max(1, settings.waterIntervalHours)
        let snoozedUntil = snoozeDate(settings)
        return Array(stride(from: start, through: end, by: step)).filter { hour in
            guard !isQuiet(hour, start: settings.quietHoursStartHour, end: settings.quietHoursEndHour) else { return false }
            guard let snoozedUntil else { return true }
            let today = calendar.startOfDay(for: now)
            let fire = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) ?? now
            let nextFire = fire > now ? fire : (calendar.date(byAdding: .day, value: 1, to: fire) ?? fire)
            return nextFire > snoozedUntil
        }
    }

    /// Next seven evenings at `hour`, skipping today when the goal is met or
    /// the hour has passed.
    static func streakDates(hour: Int, goalMetToday: Bool, now: Date, calendar: Calendar, quietStart: Int = 22, quietEnd: Int = 7) -> [Date] {
        let today = calendar.startOfDay(for: now)
        let adjustedHour = isQuiet(hour, start: quietStart, end: quietEnd) ? max(0, min(23, quietEnd)) : max(0, min(23, hour))
        return (0..<7).compactMap { offset -> Date? in
            if offset == 0 && goalMetToday { return nil }
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let fire = calendar.date(bySettingHour: adjustedHour, minute: 0, second: 0, of: day),
                  fire > now else { return nil }
            return fire
        }
    }

    static func isQuiet(_ hour: Int, start: Int, end: Int) -> Bool {
        let start = max(0, min(23, start))
        let end = max(0, min(23, end))
        guard start != end else { return false }
        return start < end ? (hour >= start && hour < end) : (hour >= start || hour < end)
    }

    private static func snoozeDate(_ settings: ReminderSettings) -> Date? {
        guard let date = settings.waterSnoozedUntil, date > .now else { return nil }
        guard isQuiet(Calendar.current.component(.hour, from: date), start: settings.quietHoursStartHour, end: settings.quietHoursEndHour) else { return date }
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        guard let sameDayEnd = calendar.date(bySettingHour: settings.quietHoursEndHour, minute: 0, second: 0, of: day) else { return nil }
        if sameDayEnd > date { return sameDayEnd }
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
        return calendar.date(bySettingHour: settings.quietHoursEndHour, minute: 0, second: 0, of: nextDay)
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

    private nonisolated static func add(id: String, title: String, body: String, components: DateComponents, repeats: Bool, soundEnabled: Bool = true) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = soundEnabled ? .default : nil
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: repeats)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            UNUserNotificationCenter.current().add(request) { _ in continuation.resume() }
        }
    }

    private nonisolated static func addAtDate(id: String, title: String, body: String, date: Date, soundEnabled: Bool) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = soundEnabled ? .default : nil
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, date.timeIntervalSinceNow), repeats: false)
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
