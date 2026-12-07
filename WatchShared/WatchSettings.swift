import Foundation
import ProjectGoKit

/// What the iPhone tells the Watch. Sent as the WatchConnectivity
/// application context, which only ever holds the latest value.
struct WatchSettings: Codable, Equatable, Sendable {
    var stepGoal = GoalLimits.defaultSteps
    var waterGoal = GoalLimits.defaultWaterMillilitres
    var volumeUnit: VolumeUnit = .millilitres
    var themeID = "night"

    static let contextKey = "settings"
}
