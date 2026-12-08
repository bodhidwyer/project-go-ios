import Foundation
import Observation
import ProjectGoKit

/// User settings. Stored as one JSON blob in the shared App Group defaults so
/// widgets and App Intents read exactly what the app reads.
struct PreferencesSnapshot: Codable, Equatable, Sendable {
    var stepGoals = GoalHistory(fallback: Double(GoalLimits.defaultSteps))
    var waterGoals = GoalHistory(fallback: GoalLimits.defaultWaterMillilitres)
    var volumeUnit: VolumeUnit = Locale.current.measurementSystem == .us ? .fluidOunces : .millilitres
    var distanceUnit: DistanceUnit = Locale.current.measurementSystem == .metric ? .kilometres : .miles
    var themeID: Theme.ID = .system
    var hapticsEnabled = true
    var hasCompletedOnboarding = false
    var customServingsMillilitres: [Double] = []
    var reminders = ReminderSettings()
    var walkSuggestionsUseLocation = false
    var preferredWalkingHours = 7...21
    /// How much sleep counts as a full night, in hours.
    var sleepNeedHours = 8.0
    /// Used for max heart rate when Health has no date of birth.
    var birthYear: Int?
    /// The coach only sees a health summary when this is on.
    var coachSharesHealthSummary = false

    init() {}

    /// Every key is optional so adding a setting never wipes saved ones.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PreferencesSnapshot()
        stepGoals = try c.decodeIfPresent(GoalHistory.self, forKey: .stepGoals) ?? d.stepGoals
        waterGoals = try c.decodeIfPresent(GoalHistory.self, forKey: .waterGoals) ?? d.waterGoals
        volumeUnit = (try? c.decodeIfPresent(VolumeUnit.self, forKey: .volumeUnit)) ?? d.volumeUnit
        distanceUnit = (try? c.decodeIfPresent(DistanceUnit.self, forKey: .distanceUnit)) ?? d.distanceUnit
        themeID = (try? c.decodeIfPresent(Theme.ID.self, forKey: .themeID)) ?? d.themeID
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? d.hapticsEnabled
        hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? d.hasCompletedOnboarding
        customServingsMillilitres = try c.decodeIfPresent([Double].self, forKey: .customServingsMillilitres) ?? d.customServingsMillilitres
        reminders = (try? c.decodeIfPresent(ReminderSettings.self, forKey: .reminders)) ?? d.reminders
        walkSuggestionsUseLocation = try c.decodeIfPresent(Bool.self, forKey: .walkSuggestionsUseLocation) ?? d.walkSuggestionsUseLocation
        preferredWalkingHours = (try? c.decodeIfPresent(ClosedRange<Int>.self, forKey: .preferredWalkingHours)) ?? d.preferredWalkingHours
        sleepNeedHours = try c.decodeIfPresent(Double.self, forKey: .sleepNeedHours) ?? d.sleepNeedHours
        birthYear = try c.decodeIfPresent(Int.self, forKey: .birthYear)
        coachSharesHealthSummary = try c.decodeIfPresent(Bool.self, forKey: .coachSharesHealthSummary) ?? d.coachSharesHealthSummary
    }
}

struct ReminderSettings: Codable, Equatable, Sendable {
    var waterEnabled = false
    /// Remind every N hours inside the window.
    var waterIntervalHours = 2
    var waterWindowStartHour = 9
    var waterWindowEndHour = 20
    var streakEnabled = false
    /// Evening nudge if the step goal isn't met and the streak is at risk.
    var streakHour = 19
}

@MainActor
@Observable
final class Preferences {
    private(set) var snapshot: PreferencesSnapshot
    private let defaults: UserDefaults
    private static let key = "preferences.v1"

    init(defaults: UserDefaults = UserDefaults(suiteName: AppConfiguration.appGroup) ?? .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.key),
           let decoded = try? JSONDecoder().decode(PreferencesSnapshot.self, from: data) {
            snapshot = decoded
        } else {
            snapshot = PreferencesSnapshot()
        }
        Haptics.isEnabled = snapshot.hapticsEnabled
    }


    func stepGoal(on day: DayKey = DayKey(.now)) -> Int {
        Int(snapshot.stepGoals.goal(on: day))
    }

    func waterGoal(on day: DayKey = DayKey(.now)) -> Double {
        snapshot.waterGoals.goal(on: day)
    }

    func update(_ change: (inout PreferencesSnapshot) -> Void) {
        var copy = snapshot
        change(&copy)
        guard copy != snapshot else { return }
        snapshot = copy
        Haptics.isEnabled = copy.hapticsEnabled
        if let data = try? JSONEncoder().encode(copy) {
            defaults.set(data, forKey: Self.key)
        }
    }

    /// Goal changes apply from today onward; past days keep the goal they had.
    func setStepGoal(_ steps: Int) {
        update { $0.stepGoals.set(Double(GoalLimits.clampSteps(steps)), from: DayKey(.now)) }
    }

    func setWaterGoal(_ millilitres: Double) {
        update { $0.waterGoals.set(GoalLimits.clampWater(millilitres), from: DayKey(.now)) }
    }
}
