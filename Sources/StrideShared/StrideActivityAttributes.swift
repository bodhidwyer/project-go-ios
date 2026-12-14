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
        /// Set while a walk is being recorded on the iPhone: "1.24 km".
        /// Older activities decode without these, so they stay optional.
        public var walkDistance: String?
        /// "12:05 /km", or nil until there's enough distance for a pace.
        public var walkPace: String?
        /// When the recorded walk was paused, so the timer can stop there.
        public var walkPausedAt: Date?

        public init(steps: Int, stepGoal: Int, waterMillilitres: Int, startedAt: Date, walkDistance: String? = nil, walkPace: String? = nil, walkPausedAt: Date? = nil) {
            self.steps = steps
            self.stepGoal = stepGoal
            self.waterMillilitres = waterMillilitres
            self.startedAt = startedAt
            self.walkDistance = walkDistance
            self.walkPace = walkPace
            self.walkPausedAt = walkPausedAt
        }

        /// True for a walk recorded on the iPhone, false for the step
        /// progress activity started from Tools.
        public var isRecordedWalk: Bool { walkDistance != nil }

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
