import Foundation

/// A transparent, rule-based planner. It is deliberately not called "AI":
/// every number it produces can be explained from the inputs below.
///
/// Rules:
/// 1. Baseline is the median of the last 14 recorded days (robust to one
///    huge hike or one sick day). With fewer than 5 recorded days we use the
///    level the user tells us instead.
/// 2. The daily target rises at most 10% (minimum 500 steps) per week, a
///    conservative ramp in line with common progressive-overload guidance.
/// 3. The extra walking a day can ask for is capped by the minutes the user
///    says they have, at their chosen pace.
/// 4. If the goal can't be reached safely in the chosen time, the plan says
///    so and reports the target it *can* reach.
public enum WalkingPace: String, CaseIterable, Codable, Sendable {
    case easy, steady, brisk

    /// Approximate steps per minute while walking.
    public var cadence: Double {
        switch self {
        case .easy: 90
        case .steady: 105
        case .brisk: 120
        }
    }
}

public struct WalkingPlanRequest: Equatable, Sendable {
    public var targetDailySteps: Int
    public var weeks: Int
    public var availableMinutesPerDay: Int
    public var pace: WalkingPace
    public var walkingDaysPerWeek: Int
    /// Used only when there isn't enough history to compute a baseline.
    public var selfReportedDailySteps: Int?

    public init(targetDailySteps: Int, weeks: Int, availableMinutesPerDay: Int, pace: WalkingPace, walkingDaysPerWeek: Int = 7, selfReportedDailySteps: Int? = nil) {
        self.targetDailySteps = targetDailySteps
        self.weeks = weeks
        self.availableMinutesPerDay = availableMinutesPerDay
        self.pace = pace
        self.walkingDaysPerWeek = walkingDaysPerWeek
        self.selfReportedDailySteps = selfReportedDailySteps
    }

    public static let weekRange = 2...12
    public static let minutesRange = 10...120
}

public struct WalkingPlanWeek: Equatable, Codable, Sendable {
    public let index: Int
    public let dailyTarget: Int
    /// Extra walking minutes per walking day, on top of the baseline.
    public let extraMinutes: Int

    public init(index: Int, dailyTarget: Int, extraMinutes: Int) {
        self.index = index
        self.dailyTarget = dailyTarget
        self.extraMinutes = extraMinutes
    }
}

public struct WalkingPlanDraft: Equatable, Sendable {
    public enum BaselineSource: Equatable, Sendable {
        case history(recordedDays: Int)
        case selfReported
        case defaultEstimate
    }

    public let baseline: Int
    public let baselineSource: BaselineSource
    public let requestedTarget: Int
    public let achievableTarget: Int
    public let weeks: [WalkingPlanWeek]

    public var wasTargetReduced: Bool { achievableTarget < requestedTarget }
    /// False when the target is no higher than what the user already walks.
    /// Every week would then ask for the same thing, which isn't a plan.
    public var raisesTheBar: Bool { requestedTarget > baseline }
}

public enum WalkingPlanner {
    public static let maxWeeklyIncreaseRatio = 0.10
    public static let minWeeklyIncrease = 500
    static let defaultBaseline = 4_000

    /// A first target to offer: a clear step up from what the user already
    /// walks (a fifth more, and at least 1,500 steps), on the goal grid.
    public static func suggestedTarget(baseline: Int) -> Int {
        let raised = max(Double(baseline) * 1.2, Double(baseline + 1_500))
        let increment = Double(GoalLimits.stepIncrement)
        let snapped = Int((raised / increment).rounded(.up) * increment)
        return min(max(snapped, GoalLimits.steps.lowerBound), GoalLimits.steps.upperBound)
    }

    public static func baseline(from history: [DayKey: Double], today: DayKey, calendar: Calendar = .current) -> (Int, WalkingPlanDraft.BaselineSource)? {
        let window = today.adding(days: -14, calendar: calendar)...today.adding(days: -1, calendar: calendar)
        let values = history.filter { window.contains($0.key) }.map(\.value).sorted()
        guard values.count >= 5 else { return nil }
        let mid = values.count / 2
        let median = values.count.isMultiple(of: 2) ? (values[mid - 1] + values[mid]) / 2 : values[mid]
        return (Int(median.rounded()), .history(recordedDays: values.count))
    }

    public static func makePlan(_ request: WalkingPlanRequest, history: [DayKey: Double], today: DayKey, calendar: Calendar = .current) -> WalkingPlanDraft {
        let weeksCount = min(max(request.weeks, WalkingPlanRequest.weekRange.lowerBound), WalkingPlanRequest.weekRange.upperBound)
        let minutes = min(max(request.availableMinutesPerDay, WalkingPlanRequest.minutesRange.lowerBound), WalkingPlanRequest.minutesRange.upperBound)

        let (base, source): (Int, WalkingPlanDraft.BaselineSource)
        if let computed = baseline(from: history, today: today, calendar: calendar) {
            (base, source) = computed
        } else if let reported = request.selfReportedDailySteps, reported > 0 {
            (base, source) = (reported, .selfReported)
        } else {
            (base, source) = (defaultBaseline, .defaultEstimate)
        }

        let requested = GoalLimits.clampSteps(request.targetDailySteps)
        let capacityCeiling = base + Int(Double(minutes) * request.pace.cadence)

        var weeks: [WalkingPlanWeek] = []
        var current = Double(base)
        for index in 0..<weeksCount {
            let step = max(Double(minWeeklyIncrease), current * maxWeeklyIncreaseRatio)
            current = min(current + step, Double(requested), Double(capacityCeiling))
            // A plan never asks for less than the user already walks.
            let target = max(base, roundToHundred(current))
            let extra = Int((Double(max(0, target - base)) / request.pace.cadence).rounded(.up))
            weeks.append(WalkingPlanWeek(index: index, dailyTarget: target, extraMinutes: extra))
        }

        return WalkingPlanDraft(
            baseline: base,
            baselineSource: source,
            requestedTarget: requested,
            achievableTarget: weeks.last?.dailyTarget ?? base,
            weeks: weeks
        )
    }

    private static func roundToHundred(_ value: Double) -> Int {
        Int((value / 100).rounded()) * 100
    }
}

/// How well the user has followed a plan so far.
public struct PlanAdherence: Equatable, Sendable {
    public let daysElapsed: Int
    public let daysOnTarget: Int

    public var rate: Double? {
        daysElapsed > 0 ? Double(daysOnTarget) / Double(daysElapsed) : nil
    }

    /// - Parameters:
    ///   - start: the plan's first day.
    ///   - weeks: plan weeks; week `n` covers days `7n..<7n+7` from `start`.
    ///   - steps: recorded daily steps. Days without data count as missed.
    public init(start: DayKey, weeks: [WalkingPlanWeek], steps: [DayKey: Double], today: DayKey, calendar: Calendar = .current) {
        let planLength = weeks.count * 7
        let elapsedThroughYesterday = max(0, min(planLength, start.days(until: today, calendar: calendar)))
        var hits = 0
        for offset in 0..<elapsedThroughYesterday {
            let day = start.adding(days: offset, calendar: calendar)
            let target = Double(weeks[offset / 7].dailyTarget)
            if let value = steps[day], value >= target { hits += 1 }
        }
        daysElapsed = elapsedThroughYesterday
        daysOnTarget = hits
    }
}
