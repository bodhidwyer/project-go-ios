import Foundation

/// Goals change over time. A day must be judged against the goal that was
/// active on that day, not today's goal, otherwise raising your goal would
/// retroactively break an old streak.
public struct GoalHistory: Codable, Equatable, Sendable {
    public struct Change: Codable, Equatable, Sendable {
        public let effectiveFrom: DayKey
        public let value: Double

        public init(effectiveFrom: DayKey, value: Double) {
            self.effectiveFrom = effectiveFrom
            self.value = value
        }
    }

    public private(set) var changes: [Change]
    public let fallback: Double

    public init(fallback: Double, changes: [Change] = []) {
        self.fallback = fallback
        self.changes = changes.sorted { $0.effectiveFrom < $1.effectiveFrom }
    }

    public func goal(on day: DayKey) -> Double {
        changes.last(where: { $0.effectiveFrom <= day })?.value ?? fallback
    }

    /// Records a new goal starting on `day`. A second change on the same day
    /// replaces the first rather than stacking.
    public mutating func set(_ value: Double, from day: DayKey) {
        changes.removeAll { $0.effectiveFrom == day }
        changes.append(Change(effectiveFrom: day, value: value))
        changes.sort { $0.effectiveFrom < $1.effectiveFrom }
    }
}
