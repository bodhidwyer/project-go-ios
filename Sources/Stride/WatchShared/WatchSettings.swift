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

    static let contextKey = "settings"

    /// True when the scores were worked out for `day`. Yesterday's
    /// recovery says nothing about today.
    func scoresAreFor(_ day: DayKey) -> Bool {
        scoresDay == day
    }
}
