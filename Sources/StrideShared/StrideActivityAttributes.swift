#if canImport(ActivityKit)
import ActivityKit
import Foundation

/// The Live Activity shown on the Lock Screen and in the Dynamic Island
/// while a walk is in progress. The app starts, updates and ends it
/// (Features/LiveActivity); the widget extension draws it.
public struct StrideActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var steps: Int
        public var stepGoal: Int
        public var waterMillilitres: Int
        public var startedAt: Date

        public init(steps: Int, stepGoal: Int, waterMillilitres: Int, startedAt: Date) {
            self.steps = steps
            self.stepGoal = stepGoal
            self.waterMillilitres = waterMillilitres
            self.startedAt = startedAt
        }

        public var fraction: Double {
            guard stepGoal > 0 else { return 0 }
            return min(Double(steps) / Double(stepGoal), 1)
        }
    }

    /// Fixed for the activity's life.
    public var title: String

    public init(title: String) {
        self.title = title
    }
}
#endif
