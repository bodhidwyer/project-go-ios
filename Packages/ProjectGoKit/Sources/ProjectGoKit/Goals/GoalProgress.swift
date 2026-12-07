import Foundation

/// Progress of one value towards one goal. Used for steps and water alike.
public struct GoalProgress: Equatable, Sendable {
    public let value: Double
    public let goal: Double

    public init(value: Double, goal: Double) {
        self.value = max(0, value)
        self.goal = max(0, goal)
    }

    /// Unclamped ratio. 1.4 means 140% of the goal. Zero when there's no goal.
    public var ratio: Double {
        goal > 0 ? value / goal : 0
    }

    /// Ratio clamped to 0...1, for rings, bars and water levels.
    public var fraction: Double {
        min(1, ratio)
    }

    /// Whole percent, rounded down so "100%" only ever appears once the goal
    /// is truly met.
    public var percent: Int {
        Int((ratio * 100).rounded(.down))
    }

    public var remaining: Double {
        max(0, goal - value)
    }

    public var isComplete: Bool {
        goal > 0 && value >= goal
    }
}

/// Sensible bounds for user-editable goals. The UI steppers and App Intents
/// both clamp through these so no path can store an absurd goal.
public enum GoalLimits {
    public static let steps: ClosedRange<Int> = 1_000...50_000
    public static let stepIncrement = 500
    public static let defaultSteps = 8_000

    public static let waterMillilitres: ClosedRange<Double> = 500...6_000
    public static let waterIncrementMillilitres: Double = 100
    public static let defaultWaterMillilitres: Double = 2_500

    public static func clampSteps(_ value: Int) -> Int {
        let snapped = Int((Double(value) / Double(stepIncrement)).rounded()) * stepIncrement
        return min(max(snapped, steps.lowerBound), steps.upperBound)
    }

    public static func clampWater(_ millilitres: Double) -> Double {
        let snapped = (millilitres / waterIncrementMillilitres).rounded() * waterIncrementMillilitres
        return min(max(snapped, waterMillilitres.lowerBound), waterMillilitres.upperBound)
    }
}
