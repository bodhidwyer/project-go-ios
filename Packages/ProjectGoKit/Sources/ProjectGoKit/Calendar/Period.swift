import Foundation

/// The ranges the Insights and Steps screens can show.
public enum PeriodKind: String, CaseIterable, Codable, Sendable {
    case day, week, month, year
}

public struct Period: Hashable, Sendable {
    public let kind: PeriodKind
    public let days: ClosedRange<DayKey>

    public init(kind: PeriodKind, days: ClosedRange<DayKey>) {
        self.kind = kind
        self.days = days
    }

    /// The period of `kind` that contains `day`. Weeks follow the calendar's
    /// `firstWeekday`, so a Monday-first locale gets Monday-first weeks.
    public static func containing(_ day: DayKey, kind: PeriodKind, calendar: Calendar = .current) -> Period {
        let date = day.startDate(in: calendar)
        let component: Calendar.Component
        switch kind {
        case .day: return Period(kind: .day, days: day...day)
        case .week: component = .weekOfYear
        case .month: component = .month
        case .year: component = .year
        }
        guard let interval = calendar.dateInterval(of: component, for: date) else {
            return Period(kind: kind, days: day...day)
        }
        let first = DayKey(interval.start, calendar: calendar)
        // `end` is exclusive, so step back one second to land on the last day.
        let last = DayKey(interval.end.addingTimeInterval(-1), calendar: calendar)
        return Period(kind: kind, days: first...last)
    }

    public func previous(calendar: Calendar = .current) -> Period {
        Period.containing(days.lowerBound.adding(days: -1, calendar: calendar), kind: kind, calendar: calendar)
    }

    public func next(calendar: Calendar = .current) -> Period {
        Period.containing(days.upperBound.adding(days: 1, calendar: calendar), kind: kind, calendar: calendar)
    }
}
