import Foundation
import ProjectGoKit

/// What the iPhone tells the Watch. Sent as the WatchConnectivity
/// application context, which only ever holds the latest value. It goes
/// straight between your own paired iPhone and Watch.
struct WatchSettings: Codable, Equatable, Sendable {
    var stepGoal = GoalLimits.defaultSteps
    var waterGoal = GoalLimits.defaultWaterMillilitres
    var volumeUnit: VolumeUnit = .millilitres
    var themeID = "night"
    /// Today's scores, worked out on the iPhone. Only valid for `scoresDay`.
    var scoresDay: DayKey?
    var sleepScore: Int?
    var recoveryScore: Int?
    var strainScore: Int?
    /// The day's one-line read, such as "Well recovered".
    var brief: String?
    /// Whether Stride Plus is unlocked on the iPhone. Heart-rate zone walks
    /// need it. Optional so older contexts still decode.
    var isPlus: Bool?
    /// The step streak, for the streak complication.
    var streak: Int?
    /// Resting and maximum heart rate, for zone walks. They're the numbers
    /// the strain score uses, so the zones match on both devices.
    var restingHeartRate: Double?
    var maxHeartRate: Double?
    /// True when the maximum is a guess because no age is known.
    var heartRateIsEstimated: Bool?

    static let contextKey = "settings"

    /// The zones the iPhone worked out, or nil before it has sent any.
    var heartZones: HeartRateZones? {
        guard let restingHeartRate, let maxHeartRate else { return nil }
        return HeartRateZones(resting: restingHeartRate, maximum: maxHeartRate)
    }

    /// True when the scores were worked out for `day`. Yesterday's
    /// recovery says nothing about today.
    func scoresAreFor(_ day: DayKey) -> Bool {
        scoresDay == day
    }
}
