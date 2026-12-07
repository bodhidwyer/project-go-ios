import Foundation

/// Aggregates for one period (a week, a month, a year).
///
/// `values` only holds days that actually have data. A day missing from the
/// dictionary means "no data" (phone off, no permission, before install),
/// which is different from a recorded zero. Averages and lows ignore missing
/// days so a week with two days of data doesn't look like five lazy days.
public struct PeriodSummary: Equatable, Sendable {
    public struct DayValue: Equatable, Sendable {
        public let day: DayKey
        public let value: Double
    }

    public let period: Period
    public let total: Double
    public let recordedDays: Int
    public let elapsedDays: Int
    public let average: Double?
    public let best: DayValue?
    public let lowest: DayValue?
    public let goalDays: Int

    /// Minimum recorded days before we'll draw conclusions (averages, trends,
    /// comparisons) for each period length.
    public static func minimumDays(for kind: PeriodKind) -> Int {
        switch kind {
        case .day: 1
        case .week: 3
        case .month: 7
        case .year: 30
        }
    }

    public var hasEnoughData: Bool {
        recordedDays >= Self.minimumDays(for: period.kind)
    }

    /// Share of elapsed days with data where the goal was met.
    public var goalCompletionRate: Double? {
        recordedDays > 0 ? Double(goalDays) / Double(recordedDays) : nil
    }

    public init(period: Period, values: [DayKey: Double], goals: GoalHistory, today: DayKey, calendar: Calendar = .current) {
        self.period = period
        let lastCounted = min(period.days.upperBound, today)
        let window = period.days.lowerBound...max(period.days.lowerBound, lastCounted)
        let inPeriod = values
            .filter { window.contains($0.key) && $0.key <= today }
            .map { DayValue(day: $0.key, value: $0.value) }
            .sorted { $0.day < $1.day }

        self.total = inPeriod.reduce(0) { $0 + $1.value }
        self.recordedDays = inPeriod.count
        self.elapsedDays = period.days.lowerBound > today ? 0 : window.days(calendar: calendar).count
        self.average = inPeriod.isEmpty ? nil : total / Double(inPeriod.count)
        // Ties resolve to the earliest day, which is when the record was set.
        self.best = inPeriod.reduce(Optional<DayValue>.none) { current, next in
            guard let current else { return next }
            return next.value > current.value ? next : current
        }
        self.lowest = inPeriod.reduce(Optional<DayValue>.none) { current, next in
            guard let current else { return next }
            return next.value < current.value ? next : current
        }
        self.goalDays = inPeriod.filter { GoalProgress(value: $0.value, goal: goals.goal(on: $0.day)).isComplete }.count
    }

    /// Change in average versus `previous`, as a ratio (0.12 = +12%). Nil when
    /// either side lacks enough data to make the comparison honest.
    public func change(comparedTo previous: PeriodSummary) -> Double? {
        guard hasEnoughData, previous.hasEnoughData,
              let mine = average, let theirs = previous.average, theirs > 0 else { return nil }
        return (mine - theirs) / theirs
    }
}

/// Personal records across all recorded history.
public struct PersonalRecords: Equatable, Sendable {
    public let bestDay: PeriodSummary.DayValue?
    public let bestWeekTotal: Double?
    public let bestWeekStart: DayKey?

    public init(values: [DayKey: Double], calendar: Calendar = .current) {
        let sorted = values.map { PeriodSummary.DayValue(day: $0.key, value: $0.value) }.sorted { $0.day < $1.day }
        bestDay = sorted.reduce(Optional<PeriodSummary.DayValue>.none) { current, next in
            guard let current else { return next }
            return next.value > current.value ? next : current
        }
        var weekly: [DayKey: Double] = [:]
        for item in sorted {
            let start = Period.containing(item.day, kind: .week, calendar: calendar).days.lowerBound
            weekly[start, default: 0] += item.value
        }
        let top = weekly.max { lhs, rhs in
            lhs.value == rhs.value ? lhs.key > rhs.key : lhs.value < rhs.value
        }
        bestWeekTotal = top?.value
        bestWeekStart = top?.key
    }
}
