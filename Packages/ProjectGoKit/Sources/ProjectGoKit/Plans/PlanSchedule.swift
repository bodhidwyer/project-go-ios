import Foundation

/// Where a stored plan stands on a given day. Week `n` covers the seven days
/// starting `7n` days after `start`.
public struct PlanSchedule: Equatable, Sendable {
    public let start: DayKey
    public let weeks: [WalkingPlanWeek]

    public init(start: DayKey, weeks: [WalkingPlanWeek]) {
        self.start = start
        self.weeks = weeks
    }

    public var lengthInDays: Int { weeks.count * 7 }

    public func lastDay(calendar: Calendar = .current) -> DayKey {
        start.adding(days: max(0, lengthInDays - 1), calendar: calendar)
    }

    /// Zero-based day offset, or nil when `day` is outside the plan.
    public func offset(of day: DayKey, calendar: Calendar = .current) -> Int? {
        let offset = start.days(until: day, calendar: calendar)
        return (0..<lengthInDays).contains(offset) ? offset : nil
    }

    public func week(containing day: DayKey, calendar: Calendar = .current) -> WalkingPlanWeek? {
        offset(of: day, calendar: calendar).map { weeks[$0 / 7] }
    }

    public func target(on day: DayKey, calendar: Calendar = .current) -> Int? {
        week(containing: day, calendar: calendar)?.dailyTarget
    }

    public func isFinished(by today: DayKey, calendar: Calendar = .current) -> Bool {
        today > lastDay(calendar: calendar)
    }

    /// Plan achievements earned by this plan, with the day each was earned.
    /// - "plan.first-week": every day of some plan week met its target.
    /// - "plan.completed": the plan ran to the end with at least 80% of days on target.
    public func milestones(steps: [DayKey: Double], today: DayKey, calendar: Calendar = .current) -> [String: DayKey] {
        var result: [String: DayKey] = [:]
        for week in weeks {
            let days = (0..<7).map { start.adding(days: week.index * 7 + $0, calendar: calendar) }
            guard let last = days.last, last < today else { continue }
            let allMet = days.allSatisfy { (steps[$0] ?? 0) >= Double(week.dailyTarget) }
            if allMet {
                result["plan.first-week"] = last
                break
            }
        }
        if isFinished(by: today, calendar: calendar) {
            let adherence = PlanAdherence(start: start, weeks: weeks, steps: steps, today: today, calendar: calendar)
            if let rate = adherence.rate, rate >= 0.8 {
                result["plan.completed"] = lastDay(calendar: calendar)
            }
        }
        return result
    }
}
