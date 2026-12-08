import Foundation

/// Running totals through a day, for the step chart and the timeline.
public enum DayProgress {
    public struct Point: Equatable, Sendable {
        public let date: Date
        public let total: Double
    }

    /// Hourly amounts turned into a running total at the end of each hour.
    /// The first point is midnight at zero so the line starts on the axis.
    public static func cumulative(hourly: [Date: Double], day: DayKey, calendar: Calendar = .current) -> [Point] {
        let interval = day.interval(in: calendar)
        var running = 0.0
        var points = [Point(date: interval.start, total: 0)]
        for (hour, amount) in hourly.filter({ interval.contains($0.key) }).sorted(by: { $0.key < $1.key }) {
            running += amount
            let end = min(hour.addingTimeInterval(3_600), interval.end)
            points.append(Point(date: end, total: running))
        }
        return points
    }

    /// Roughly when the goal was passed: the end of the hour in which the
    /// running total first reached it. `nil` if it wasn't reached.
    public static func goalReached(hourly: [Date: Double], goal: Double, day: DayKey, calendar: Calendar = .current) -> Date? {
        guard goal > 0 else { return nil }
        return cumulative(hourly: hourly, day: day, calendar: calendar).first { $0.total >= goal && $0.total > 0 }?.date
    }

    /// The steady pace that reaches `goal` across the waking hours, as a
    /// target value at `date`. Flat at zero before the window and at the goal
    /// after it.
    public static func pace(at date: Date, goal: Double, hours: ClosedRange<Int>, day: DayKey, calendar: Calendar = .current) -> Double {
        let start = day.startDate(in: calendar)
        guard let from = calendar.date(byAdding: .hour, value: hours.lowerBound, to: start),
              let to = calendar.date(byAdding: .hour, value: hours.upperBound, to: start),
              to > from else { return 0 }
        let fraction = min(max(date.timeIntervalSince(from) / to.timeIntervalSince(from), 0), 1)
        return goal * fraction
    }
}
