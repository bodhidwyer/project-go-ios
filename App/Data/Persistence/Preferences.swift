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
    var themeID: Theme.ID = .night
    var hapticsEnabled = true
    var hasCompletedOnboarding = false
    var customServingsMillilitres: [Double] = []
    var reminders = ReminderSettings()
    var walkSuggestionsUseLocation = false
    var preferredWalkingHours = 7...21

    // ClosedRange<Int> is Codable, so the synthesised conformance works.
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

    var theme: Theme { Theme.resolve(snapshot.themeID) }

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
