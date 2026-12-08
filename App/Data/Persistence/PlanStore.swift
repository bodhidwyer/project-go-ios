import Foundation
import Observation
import SwiftData
import ProjectGoKit

/// One saved walking plan. Weeks are stored as JSON so the plan the user
/// agreed to is frozen, even if the planner's rules change in a later version.
@Model
final class WalkingPlanRecord {
    enum Status: String, Codable { case active, paused, ended }

    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var startYear: Int
    var startMonth: Int
    var startDay: Int
    var weeksData: Data
    var baseline: Int
    var requestedTarget: Int
    var paceRaw: String
    var minutesPerDay: Int
    var statusRaw: String
    /// Day the plan was paused, so resuming can push the schedule back.
    var pausedYear: Int?
    var pausedMonth: Int?
    var pausedDay: Int?
    var endedAt: Date?

    init(draft: WalkingPlanDraft, request: WalkingPlanRequest, start: DayKey) {
        id = UUID()
        createdAt = .now
        startYear = start.year
        startMonth = start.month
        startDay = start.day
        weeksData = (try? JSONEncoder().encode(draft.weeks)) ?? Data()
        baseline = draft.baseline
        requestedTarget = draft.requestedTarget
        paceRaw = request.pace.rawValue
        minutesPerDay = request.availableMinutesPerDay
        statusRaw = Status.active.rawValue
    }

    var status: Status {
        get { Status(rawValue: statusRaw) ?? .ended }
        set { statusRaw = newValue.rawValue }
    }

    var start: DayKey {
        get { DayKey(year: startYear, month: startMonth, day: startDay) }
        set { startYear = newValue.year; startMonth = newValue.month; startDay = newValue.day }
    }

    var pausedOn: DayKey? {
        get {
            guard let pausedYear, let pausedMonth, let pausedDay else { return nil }
            return DayKey(year: pausedYear, month: pausedMonth, day: pausedDay)
        }
        set {
            pausedYear = newValue?.year
            pausedMonth = newValue?.month
            pausedDay = newValue?.day
        }
    }

    var weeks: [WalkingPlanWeek] {
        (try? JSONDecoder().decode([WalkingPlanWeek].self, from: weeksData)) ?? []
    }

    var pace: WalkingPace { WalkingPace(rawValue: paceRaw) ?? .steady }
    var schedule: PlanSchedule { PlanSchedule(start: start, weeks: weeks) }
}

@MainActor
@Observable
final class PlanStore {
    private(set) var plans: [WalkingPlanRecord] = []
    private let context: ModelContext
    private let calendar: Calendar

    init(context: ModelContext, calendar: Calendar = .current) {
        self.context = context
        self.calendar = calendar
        reload()
    }

    /// The plan that's running or paused. Only one at a time.
    var current: WalkingPlanRecord? {
        plans.first { $0.status != .ended }
    }

    /// The plan that sets today's walking target: running, not paused.
    var active: WalkingPlanRecord? {
        current.flatMap { $0.status == .active ? $0 : nil }
    }

    /// Steps to aim for on a day: the running plan's target while it lasts,
    /// otherwise the user's own goal.
    func stepTarget(on day: DayKey, goal: Int) -> Int {
        active?.schedule.target(on: day, calendar: calendar) ?? goal
    }

    var past: [WalkingPlanRecord] {
        plans.filter { $0.status == .ended }
    }

    /// Starts a plan today. Any current plan is ended first.
    func start(_ draft: WalkingPlanDraft, request: WalkingPlanRequest) {
        if let current { end(current) }
        let record = WalkingPlanRecord(draft: draft, request: request, start: DayKey(.now, calendar: calendar))
        context.insert(record)
        save()
    }

    func pause(_ plan: WalkingPlanRecord) {
        guard plan.status == .active else { return }
        plan.status = .paused
        plan.pausedOn = DayKey(.now, calendar: calendar)
        save()
    }

    /// Resuming shifts the whole schedule by the days spent paused, so a
    /// week off doesn't count as a week of missed targets.
    func resume(_ plan: WalkingPlanRecord) {
        guard plan.status == .paused, let pausedOn = plan.pausedOn else { return }
        let gap = pausedOn.days(until: DayKey(.now, calendar: calendar), calendar: calendar)
        plan.start = plan.start.adding(days: max(0, gap), calendar: calendar)
        plan.pausedOn = nil
        plan.status = .active
        save()
    }

    func end(_ plan: WalkingPlanRecord) {
        plan.status = .ended
        plan.endedAt = .now
        save()
    }

    /// Ends plans whose schedule has run out.
    func closeFinishedPlans() {
        let today = DayKey(.now, calendar: calendar)
        for plan in plans where plan.status == .active && plan.schedule.isFinished(by: today, calendar: calendar) {
            end(plan)
        }
    }

    /// Plan achievement days across every plan ever started.
    func milestones(steps: [DayKey: Double]) -> [String: DayKey] {
        let today = DayKey(.now, calendar: calendar)
        var result: [String: DayKey] = [:]
        for plan in plans {
            for (id, day) in plan.schedule.milestones(steps: steps, today: today, calendar: calendar) {
                if let existing = result[id], existing <= day { continue }
                result[id] = day
            }
        }
        return result
    }

    private func reload() {
        let descriptor = FetchDescriptor<WalkingPlanRecord>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        plans = (try? context.fetch(descriptor)) ?? []
    }

    private func save() {
        try? context.save()
        reload()
    }
}
