import Foundation

public struct AchievementDefinition: Identifiable, Hashable, Sendable {
    public enum Category: String, Sendable { case steps, water, streak, plan }

    public let id: String
    public let title: String
    public let detail: String
    public let category: Category
    /// Name of an SF Symbol. The app draws badges around these; it never uses emoji.
    public let symbol: String
}

/// Everything the evaluator needs to know about one past day.
public struct DayRecord: Equatable, Sendable {
    public let day: DayKey
    public let steps: Double?
    public let stepGoal: Double
    public let waterMillilitres: Double
    public let waterGoal: Double

    public init(day: DayKey, steps: Double?, stepGoal: Double, waterMillilitres: Double, waterGoal: Double) {
        self.day = day
        self.steps = steps
        self.stepGoal = stepGoal
        self.waterMillilitres = waterMillilitres
        self.waterGoal = waterGoal
    }
}

public enum AchievementCatalogue {
    public static let all: [AchievementDefinition] = [
        .init(id: "steps.first-goal", title: "First Finish", detail: "Hit your daily step goal for the first time.", category: .steps, symbol: "flag.checkered"),
        .init(id: "steps.10k-day", title: "Five Figures", detail: "Walk 10,000 steps in a single day.", category: .steps, symbol: "figure.walk"),
        .init(id: "steps.20k-day", title: "Long Way Round", detail: "Walk 20,000 steps in a single day.", category: .steps, symbol: "figure.hiking"),
        .init(id: "steps.1m-total", title: "The Million", detail: "Walk 1,000,000 steps in total since you started.", category: .steps, symbol: "infinity"),
        .init(id: "water.first-goal", title: "Topped Up", detail: "Reach your daily water goal for the first time.", category: .water, symbol: "drop.fill"),
        .init(id: "water.100l", title: "Hundred Litres", detail: "Log 100 litres of water in total.", category: .water, symbol: "waterbottle.fill"),
        .init(id: "water.7-days", title: "Steady Sipper", detail: "Reach your water goal 7 days in a row.", category: .water, symbol: "calendar"),
        .init(id: "streak.7", title: "One Full Week", detail: "Hit your step goal 7 days in a row.", category: .streak, symbol: "7.circle"),
        .init(id: "streak.30", title: "Month Strong", detail: "Hit your step goal 30 days in a row.", category: .streak, symbol: "30.circle"),
        .init(id: "streak.100", title: "Triple Digits", detail: "Hit your step goal 100 days in a row.", category: .streak, symbol: "crown.fill"),
        .init(id: "plan.first-week", title: "Plan in Motion", detail: "Hit every target in one week of a walking plan.", category: .plan, symbol: "map"),
        .init(id: "plan.completed", title: "Plan Complete", detail: "Finish a walking plan with at least 80% of days on target.", category: .plan, symbol: "checkmark.seal"),
    ]

    public static func definition(id: String) -> AchievementDefinition? {
        all.first { $0.id == id }
    }
}

public enum AchievementEvaluator {
    /// Walks history oldest-first and returns the day each achievement was
    /// first earned. Deterministic: running it twice gives the same dates,
    /// so re-evaluating after a data refresh never moves an unlock date.
    ///
    /// - Parameters:
    ///   - records: one per day with any data. Order doesn't matter.
    ///   - planEvents: plan milestones, keyed by achievement id, with their day.
    public static func unlocks(records: [DayRecord], planEvents: [String: DayKey] = [:], calendar: Calendar = .current) -> [String: DayKey] {
        var unlocked: [String: DayKey] = [:]
        func unlock(_ id: String, _ day: DayKey) {
            if unlocked[id] == nil { unlocked[id] = day }
        }

        var totalSteps = 0.0
        var totalWater = 0.0
        var stepRun = 0
        var waterRun = 0
        var previousDay: DayKey?

        for record in records.sorted(by: { $0.day < $1.day }) {
            let isConsecutive = previousDay.map { $0.adding(days: 1, calendar: calendar) == record.day } ?? false
            let steps = record.steps ?? 0
            totalSteps += steps
            totalWater += record.waterMillilitres

            let stepGoalMet = record.steps != nil && GoalProgress(value: steps, goal: record.stepGoal).isComplete
            let waterGoalMet = GoalProgress(value: record.waterMillilitres, goal: record.waterGoal).isComplete

            stepRun = stepGoalMet ? (isConsecutive ? stepRun + 1 : 1) : 0
            waterRun = waterGoalMet ? (isConsecutive ? waterRun + 1 : 1) : 0

            if stepGoalMet { unlock("steps.first-goal", record.day) }
            if steps >= 10_000 { unlock("steps.10k-day", record.day) }
            if steps >= 20_000 { unlock("steps.20k-day", record.day) }
            if totalSteps >= 1_000_000 { unlock("steps.1m-total", record.day) }
            if waterGoalMet { unlock("water.first-goal", record.day) }
            if totalWater >= 100_000 { unlock("water.100l", record.day) }
            if waterRun >= 7 { unlock("water.7-days", record.day) }
            if stepRun >= 7 { unlock("streak.7", record.day) }
            if stepRun >= 30 { unlock("streak.30", record.day) }
            if stepRun >= 100 { unlock("streak.100", record.day) }

            previousDay = record.day
        }

        for (id, day) in planEvents where AchievementCatalogue.definition(id: id)?.category == .plan {
            unlock(id, day)
        }
        return unlocked
    }
}
