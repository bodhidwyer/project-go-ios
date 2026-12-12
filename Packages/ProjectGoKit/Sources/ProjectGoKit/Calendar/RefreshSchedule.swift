import Foundation

/// When to ask the system for the next background refresh of widgets and
/// the Watch. The system picks the real time from how the device is used;
/// this only sets the earliest moment it may run.
public enum RefreshSchedule {
    /// In the day, an hour after `now`, which keeps steps and strain
    /// current without using up the refresh budget. Late in the evening
    /// and overnight nothing new is worth showing until the night's sleep
    /// is saved, so the next refresh waits for the morning.
    public static func earliestBegin(
        after now: Date,
        calendar: Calendar,
        interval: TimeInterval = 3_600,
        eveningHour: Int = 22,
        morning: DateComponents = DateComponents(hour: 5, minute: 30)
    ) -> Date {
        let hour = calendar.component(.hour, from: now)
        let morningHour = morning.hour ?? 5
        guard hour >= eveningHour || hour < morningHour else {
            return now.addingTimeInterval(interval)
        }
        let today = calendar.startOfDay(for: now)
        let day = hour < morningHour ? today : (calendar.date(byAdding: .day, value: 1, to: today) ?? today)
        let wake = calendar.date(bySettingHour: morningHour, minute: morning.minute ?? 0, second: 0, of: day)
        guard let wake, wake > now else { return now.addingTimeInterval(interval) }
        return wake
    }
}
