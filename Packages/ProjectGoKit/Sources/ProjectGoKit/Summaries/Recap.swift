import Foundation

/// The numbers behind a shareable recap card. Built from the same recorded
/// days as Insights, so a card never claims more than the app can show.
public struct Recap: Equatable, Sendable {
    public struct Bucket: Equatable, Sendable {
        public let start: DayKey
        public let value: Double?
    }

    public let period: Period
    public let steps: PeriodSummary
    public let waterAverage: Double?
    public let longestStreakInPeriod: Int
    /// Days for a week, months for a year. Nil value means no data at all.
    public let buckets: [Bucket]
    /// For a year: the month with the highest daily average.
    public let bestMonth: Bucket?

    public init(period: Period, steps: [DayKey: Double], water: [DayKey: Double], stepGoals: GoalHistory, waterGoals: GoalHistory, today: DayKey, calendar: Calendar = .current) {
        self.period = period
        self.steps = PeriodSummary(period: period, values: steps, goals: stepGoals, today: today, calendar: calendar)
        self.waterAverage = PeriodSummary(period: period, values: water, goals: waterGoals, today: today, calendar: calendar).average

        let completed = StreakCalculator.completedDays(values: steps.filter { period.days.contains($0.key) && $0.key <= today }, goals: stepGoals)
        self.longestStreakInPeriod = StreakCalculator.summarise(completedDays: completed, today: min(today, period.days.upperBound), calendar: calendar).longest

        switch period.kind {
        case .year:
            var months: [Bucket] = []
            var cursor = period.days.lowerBound
            while cursor <= period.days.upperBound {
                let month = Period.containing(cursor, kind: .month, calendar: calendar)
                let summary = PeriodSummary(period: month, values: steps, goals: stepGoals, today: today, calendar: calendar)
                months.append(Bucket(start: month.days.lowerBound, value: summary.average))
                cursor = month.days.upperBound.adding(days: 1, calendar: calendar)
            }
            buckets = months
            bestMonth = months.reduce(Optional<Bucket>.none) { best, next in
                guard let value = next.value else { return best }
                guard let best, let bestValue = best.value else { return next }
                return value > bestValue ? next : best
            }
        default:
            buckets = period.days.days(calendar: calendar).map { Bucket(start: $0, value: $0 <= today ? steps[$0] : nil) }
            bestMonth = nil
        }
    }
}
