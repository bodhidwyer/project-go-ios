import Foundation
import Observation
import ProjectGoKit

enum DailyFocus: String, CaseIterable, Codable, Sendable {
    case steps, water, walk

    var title: String {
        switch self {
        case .steps: "Steps"
        case .water: "Water"
        case .walk: "Next walk"
        }
    }
}

enum TodaySection: String, CaseIterable, Codable, Identifiable, Sendable {
    case brief, focus, activity, timeline, body, walk
    var id: String { rawValue }
    var title: String {
        switch self {
        case .brief: "Daily brief"
        case .focus: "Daily focus"
        case .activity: "Activity"
        case .timeline: "Day timeline"
        case .body: "Body metrics"
        case .walk: "Walking plan"
        }
    }
    static let defaults: [TodaySection] = allCases
}

enum CalendarAnnotationKind: String, CaseIterable, Codable, Sendable {
    case travel, illness, note
    var title: String {
        switch self {
        case .travel: "Travel"
        case .illness: "Illness"
        case .note: "Personal note"
        }
    }
}

enum WidgetAppearance: String, CaseIterable, Codable, Sendable, Identifiable {
    case stride, ocean, sunset, forest
    var id: String { rawValue }
    var title: String {
        switch self {
        case .stride: "Stride"
        case .ocean: "Ocean"
        case .sunset: "Sunset"
        case .forest: "Forest"
        }
    }
}

enum WidgetDetailMetric: String, CaseIterable, Codable, Sendable, Identifiable {
    case averageSteps, distance, energy, flights
    var id: String { rawValue }
    var title: String {
        switch self {
        case .averageSteps: "7-day average steps"
        case .distance: "Distance"
        case .energy: "Active energy"
        case .flights: "Flights climbed"
        }
    }
}

struct DashboardLayout: Codable, Equatable, Identifiable, Sendable {
    var id: UUID = UUID()
    var name: String
    var sections: [TodaySection]
}

struct SavedWalkPreset: Codable, Equatable, Identifiable, Sendable {
    var id: UUID = UUID()
    var name: String
    var targetSteps: Int
    var weeks: Int
    var minutesPerDay: Int
    var pace: WalkingPace
    var walkingDaysPerWeek: Int
    var selfReportedDailySteps: Int
    var preferredWalkingHours: ClosedRange<Int>? = nil
}

struct CalendarAnnotation: Codable, Equatable, Sendable {
    var kind: CalendarAnnotationKind
    var note: String
}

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
    var coachHistoryEnabled = false
    var dailyFocus: DailyFocus = .steps
    /// Sunday-first. `nil` follows the dated goal history for that weekday.
    var weeklyStepGoals: [Int?] = Array(repeating: nil, count: 7)
    /// Sunday-first weekdays with a lower, user-chosen recovery target.
    var recoveryDayWeekdays: [Int] = []
    var recoveryDayStepGoal = 4_000
    var todaySections: [TodaySection] = TodaySection.defaults
    var calendarAnnotations: [String: CalendarAnnotation] = [:]
    var widgetRefreshMinutes = 30
    var widgetAppearance: WidgetAppearance = .stride
    var widgetDetailMetrics = WidgetDetailMetric.allCases
    var dashboardLayouts: [DashboardLayout] = []
    var savedWalkPresets: [SavedWalkPreset] = []
    var habitExperimentStartedOn: DayKey?
    var habitExperimentText: String?
    var streakGraceEarnedOn: DayKey?
    var streakGraceAppliedTo: DayKey?

    func stepGoal(on day: DayKey = DayKey(.now)) -> Int {
        let weekday = Calendar.current.component(.weekday, from: day.startDate()) - 1
        if recoveryDayWeekdays.contains(weekday) {
            return GoalLimits.clampSteps(recoveryDayStepGoal)
        }
        if weeklyStepGoals.indices.contains(weekday), let goal = weeklyStepGoals[weekday] {
            return GoalLimits.clampSteps(goal)
        }
        return Int(stepGoals.goal(on: day))
    }

    var hasStreakGraceToken: Bool {
        streakGraceEarnedOn != nil && streakGraceAppliedTo == nil
    }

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
        coachHistoryEnabled = try c.decodeIfPresent(Bool.self, forKey: .coachHistoryEnabled) ?? d.coachHistoryEnabled
        dailyFocus = (try? c.decodeIfPresent(DailyFocus.self, forKey: .dailyFocus)) ?? d.dailyFocus
        weeklyStepGoals = try c.decodeIfPresent([Int?].self, forKey: .weeklyStepGoals) ?? d.weeklyStepGoals
        recoveryDayWeekdays = try c.decodeIfPresent([Int].self, forKey: .recoveryDayWeekdays) ?? d.recoveryDayWeekdays
        recoveryDayStepGoal = try c.decodeIfPresent(Int.self, forKey: .recoveryDayStepGoal) ?? d.recoveryDayStepGoal
        todaySections = (try? c.decodeIfPresent([TodaySection].self, forKey: .todaySections)) ?? d.todaySections
        calendarAnnotations = (try? c.decodeIfPresent([String: CalendarAnnotation].self, forKey: .calendarAnnotations)) ?? d.calendarAnnotations
        widgetRefreshMinutes = try c.decodeIfPresent(Int.self, forKey: .widgetRefreshMinutes) ?? d.widgetRefreshMinutes
        widgetAppearance = (try? c.decodeIfPresent(WidgetAppearance.self, forKey: .widgetAppearance)) ?? d.widgetAppearance
        widgetDetailMetrics = (try? c.decodeIfPresent([WidgetDetailMetric].self, forKey: .widgetDetailMetrics)) ?? d.widgetDetailMetrics
        dashboardLayouts = try c.decodeIfPresent([DashboardLayout].self, forKey: .dashboardLayouts) ?? d.dashboardLayouts
        savedWalkPresets = try c.decodeIfPresent([SavedWalkPreset].self, forKey: .savedWalkPresets) ?? d.savedWalkPresets
        habitExperimentStartedOn = try c.decodeIfPresent(DayKey.self, forKey: .habitExperimentStartedOn)
        habitExperimentText = try c.decodeIfPresent(String.self, forKey: .habitExperimentText)
        streakGraceEarnedOn = try c.decodeIfPresent(DayKey.self, forKey: .streakGraceEarnedOn)
        streakGraceAppliedTo = try c.decodeIfPresent(DayKey.self, forKey: .streakGraceAppliedTo)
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
    var quietHoursStartHour = 22
    var quietHoursEndHour = 7
    var waterReminderMessage = ""
    var waterSoundEnabled = true
    var waterSnoozedUntil: Date?
    var waterPausedOn: DayKey?
    var pauseWaterDuringCalendarEvents = false
    var sleepRoutineEnabled = false
    var sleepBedtimeHour = 22
    var sleepBedtimeMinute = 0
    var windDownMinutes = 30

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ReminderSettings()
        waterEnabled = try container.decodeIfPresent(Bool.self, forKey: .waterEnabled) ?? defaults.waterEnabled
        waterIntervalHours = try container.decodeIfPresent(Int.self, forKey: .waterIntervalHours) ?? defaults.waterIntervalHours
        waterWindowStartHour = try container.decodeIfPresent(Int.self, forKey: .waterWindowStartHour) ?? defaults.waterWindowStartHour
        waterWindowEndHour = try container.decodeIfPresent(Int.self, forKey: .waterWindowEndHour) ?? defaults.waterWindowEndHour
        streakEnabled = try container.decodeIfPresent(Bool.self, forKey: .streakEnabled) ?? defaults.streakEnabled
        streakHour = try container.decodeIfPresent(Int.self, forKey: .streakHour) ?? defaults.streakHour
        quietHoursStartHour = try container.decodeIfPresent(Int.self, forKey: .quietHoursStartHour) ?? defaults.quietHoursStartHour
        quietHoursEndHour = try container.decodeIfPresent(Int.self, forKey: .quietHoursEndHour) ?? defaults.quietHoursEndHour
        waterReminderMessage = try container.decodeIfPresent(String.self, forKey: .waterReminderMessage) ?? defaults.waterReminderMessage
        waterSoundEnabled = try container.decodeIfPresent(Bool.self, forKey: .waterSoundEnabled) ?? defaults.waterSoundEnabled
        waterSnoozedUntil = try container.decodeIfPresent(Date.self, forKey: .waterSnoozedUntil)
        waterPausedOn = try container.decodeIfPresent(DayKey.self, forKey: .waterPausedOn)
        pauseWaterDuringCalendarEvents = try container.decodeIfPresent(Bool.self, forKey: .pauseWaterDuringCalendarEvents) ?? defaults.pauseWaterDuringCalendarEvents
        sleepRoutineEnabled = try container.decodeIfPresent(Bool.self, forKey: .sleepRoutineEnabled) ?? defaults.sleepRoutineEnabled
        sleepBedtimeHour = try container.decodeIfPresent(Int.self, forKey: .sleepBedtimeHour) ?? defaults.sleepBedtimeHour
        sleepBedtimeMinute = try container.decodeIfPresent(Int.self, forKey: .sleepBedtimeMinute) ?? defaults.sleepBedtimeMinute
        windDownMinutes = try container.decodeIfPresent(Int.self, forKey: .windDownMinutes) ?? defaults.windDownMinutes
    }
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
        snapshot.stepGoal(on: day)
    }

    func stepGoalHistory(from start: DayKey, through end: DayKey) -> GoalHistory {
        var history = snapshot.stepGoals
        let first = max(start, DayKey(.now))
        guard first <= end else { return history }
        var day = first
        while day <= end {
            history.set(Double(stepGoal(on: day)), from: day)
            day = day.adding(days: 1)
        }
        return history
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
