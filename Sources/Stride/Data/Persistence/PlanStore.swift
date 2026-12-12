import Foundation
import Observation
import ProjectGoKit

/// One saved walking plan. The weeks are stored as they were on the day the
/// plan started, so the plan the user agreed to stays fixed even if the
/// planner's rules change in a later version.
struct WalkingPlanRecord: Codable, Equatable, Identifiable {
    enum Status: String, Codable { case active, paused, ended }

    let id: UUID
    let createdAt: Date
    var start: DayKey
    let weeks: [WalkingPlanWeek]
    let baseline: Int
    let requestedTarget: Int
    let pace: WalkingPace
    let minutesPerDay: Int
    var status: Status
    /// Day the plan was paused, so resuming can push the schedule back.
    var pausedOn: DayKey?
    var endedAt: Date?
    /// Chosen lighter blocks. Optional to decode plans saved by older builds.
    var recoveryWeeks: [Int]? = nil

    init(draft: WalkingPlanDraft, request: WalkingPlanRequest, start: DayKey) {
        id = UUID()
        createdAt = .now
        self.start = start
        weeks = draft.weeks
        baseline = draft.baseline
        requestedTarget = draft.requestedTarget
        pace = request.pace
        minutesPerDay = request.availableMinutesPerDay
        status = .active
    }

    var schedule: PlanSchedule { PlanSchedule(start: start, weeks: weeks) }

    func target(on day: DayKey, calendar: Calendar = .current) -> Int? {
        guard let target = schedule.target(on: day, calendar: calendar),
              let week = schedule.week(containing: day, calendar: calendar),
              recoveryWeeks?.contains(week.index) == true else { return schedule.target(on: day, calendar: calendar) }
        return max(baseline, Int((Double(target) * 0.8).rounded(.down)))
    }
}

@MainActor
@Observable
final class PlanStore {
    /// Every plan, newest first.
    private(set) var plans: [WalkingPlanRecord] = []
    @ObservationIgnored private var file: RecordFile<WalkingPlanRecord>
    private let calendar: Calendar

    init(file: RecordFile<WalkingPlanRecord>, calendar: Calendar = .current) {
        self.file = file
        self.calendar = calendar
        do {
            plans = try file.load().sorted { $0.createdAt > $1.createdAt }
        } catch {
            // Unreadable right now: leave the file alone and work in memory.
            self.file = .inMemory
        }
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
        active?.target(on: day, calendar: calendar) ?? goal
    }

    var past: [WalkingPlanRecord] {
        plans.filter { $0.status == .ended }
    }

    func restore(_ backup: [WalkingPlanRecord]) {
        plans = backup.sorted { $0.createdAt > $1.createdAt }
        save()
    }

    /// Starts a plan, today unless `day` says otherwise. Any current plan is
    /// ended first.
    func start(_ draft: WalkingPlanDraft, request: WalkingPlanRequest, on day: DayKey? = nil) {
        if let current { end(current) }
        let record = WalkingPlanRecord(draft: draft, request: request, start: day ?? DayKey(.now, calendar: calendar))
        plans.insert(record, at: 0)
        save()
    }

    func pause(_ plan: WalkingPlanRecord) {
        update(plan) { plan in
            guard plan.status == .active else { return }
            plan.status = .paused
            plan.pausedOn = DayKey(.now, calendar: calendar)
        }
    }

    /// Resuming shifts the whole schedule by the days spent paused, so a
    /// week off doesn't count as a week of missed targets.
    func resume(_ plan: WalkingPlanRecord) {
        update(plan) { plan in
            guard plan.status == .paused, let pausedOn = plan.pausedOn else { return }
            let gap = pausedOn.days(until: DayKey(.now, calendar: calendar), calendar: calendar)
            plan.start = plan.start.adding(days: max(0, gap), calendar: calendar)
            plan.pausedOn = nil
            plan.status = .active
        }
    }

    func end(_ plan: WalkingPlanRecord) {
        update(plan) { plan in
            plan.status = .ended
            plan.endedAt = .now
        }
    }

    func setRecoveryBlock(_ plan: WalkingPlanRecord, week: Int, enabled: Bool) {
        update(plan) { plan in
            var weeks = plan.recoveryWeeks ?? []
            if enabled, !weeks.contains(week) { weeks.append(week) }
            if !enabled { weeks.removeAll { $0 == week } }
            plan.recoveryWeeks = weeks.sorted()
        }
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

    /// Screens hold copies of a plan, so every change finds the stored copy
    /// by id, applies the change there and saves.
    private func update(_ plan: WalkingPlanRecord, _ change: (inout WalkingPlanRecord) -> Void) {
        guard let index = plans.firstIndex(where: { $0.id == plan.id }) else { return }
        var updated = plans[index]
        change(&updated)
        guard updated != plans[index] else { return }
        plans[index] = updated
        save()
    }

    private func save() {
        try? file.save(plans)
    }
}
