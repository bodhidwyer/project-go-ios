import Foundation

public struct StreakRun: Equatable, Sendable {
    public let start: DayKey
    public let end: DayKey
    public var length: Int

    public init(start: DayKey, end: DayKey, length: Int) {
        self.start = start
        self.end = end
        self.length = length
    }
}

public struct StreakSummary: Equatable, Sendable {
    /// Consecutive goal days ending today, or ending yesterday if today's goal
    /// isn't met yet. The day isn't over, so the streak is still alive.
    public let current: Int
    public let longest: Int
    /// True when the current streak relies on today being completed later.
    public let isAtRiskToday: Bool
    /// All runs of 2+ days, newest first. Single days aren't streaks.
    public let history: [StreakRun]
}

public enum StreakCalculator {
    /// - Parameters:
    ///   - completedDays: days on which the goal was met.
    ///   - today: the user's current calendar day.
    public static func summarise(completedDays: Set<DayKey>, today: DayKey, calendar: Calendar = .current) -> StreakSummary {
        let ordered = completedDays.filter { $0 <= today }.sorted()
        var runs: [StreakRun] = []
        for day in ordered {
            if var last = runs.last, last.end.adding(days: 1, calendar: calendar) == day {
                last = StreakRun(start: last.start, end: day, length: last.length + 1)
                runs[runs.count - 1] = last
            } else {
                runs.append(StreakRun(start: day, end: day, length: 1))
            }
        }

        let yesterday = today.adding(days: -1, calendar: calendar)
        let current: Int
        let atRisk: Bool
        if let last = runs.last, last.end == today {
            current = last.length
            atRisk = false
        } else if let last = runs.last, last.end == yesterday {
            current = last.length
            atRisk = true
        } else {
            current = 0
            atRisk = false
        }

        return StreakSummary(
            current: current,
            longest: runs.map(\.length).max() ?? 0,
            isAtRiskToday: atRisk,
            history: runs.filter { $0.length >= 2 }.reversed()
        )
    }

    /// Convenience: derive completed days from daily values and a goal history.
    public static func completedDays(values: [DayKey: Double], goals: GoalHistory) -> Set<DayKey> {
        Set(values.compactMap { day, value in
            GoalProgress(value: value, goal: goals.goal(on: day)).isComplete ? day : nil
        })
    }
}
