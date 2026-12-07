import Foundation

/// A calendar day, independent of time of day and time zone.
///
/// Daily totals, streaks and goals are keyed by `DayKey` rather than `Date`
/// so that a walk logged at 23:50 in London still belongs to the same day
/// after the user flies to New York. The day is resolved once, with the
/// calendar in effect when the sample was recorded.
public struct DayKey: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    /// Midnight at the start of this day in `calendar`'s time zone.
    public func startDate(in calendar: Calendar = .current) -> Date {
        let parts = DateComponents(year: year, month: month, day: day)
        // `date(from:)` only fails for nonsense components, which the
        // initialisers above cannot produce.
        return calendar.date(from: parts) ?? Date(timeIntervalSince1970: 0)
    }

    /// The half-open interval covering this day. Uses calendar arithmetic so
    /// 23- and 25-hour daylight-saving days come out right.
    public func interval(in calendar: Calendar = .current) -> DateInterval {
        let start = startDate(in: calendar)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
        return DateInterval(start: start, end: end)
    }

    public func adding(days: Int, calendar: Calendar = .current) -> DayKey {
        let start = startDate(in: calendar)
        let shifted = calendar.date(byAdding: .day, value: days, to: start) ?? start
        return DayKey(shifted, calendar: calendar)
    }

    /// Whole days from `self` to `other` (positive when `other` is later).
    public func days(until other: DayKey, calendar: Calendar = .current) -> Int {
        calendar.dateComponents([.day], from: startDate(in: calendar), to: other.startDate(in: calendar)).day ?? 0
    }

    public static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }
}

public extension ClosedRange where Bound == DayKey {
    /// Every day in the range, oldest first.
    func days(calendar: Calendar = .current) -> [DayKey] {
        var result: [DayKey] = []
        var cursor = lowerBound
        while cursor <= upperBound {
            result.append(cursor)
            cursor = cursor.adding(days: 1, calendar: calendar)
        }
        return result
    }
}
