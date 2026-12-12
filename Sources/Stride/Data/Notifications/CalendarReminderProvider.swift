import EventKit
import Foundation

/// Reads event times only. Titles, locations and notes never leave EventKit.
actor CalendarReminderProvider {
    static let shared = CalendarReminderProvider()
    private let store = EKEventStore()

    func requestAccess() async -> Bool {
        if EKEventStore.authorizationStatus(for: .event) == .fullAccess { return true }
        do { return try await store.requestFullAccessToEvents() }
        catch { return false }
    }

    func busyIntervals(from start: Date, through end: Date) -> [DateInterval]? {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        return store.events(matching: predicate).compactMap { event in
            guard !event.isAllDay, let eventStart = event.startDate, let eventEnd = event.endDate,
                  eventEnd > eventStart else { return nil }
            return DateInterval(start: eventStart, end: eventEnd)
        }
    }
}
