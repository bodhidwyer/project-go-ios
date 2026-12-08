import Foundation
import WidgetKit
import ProjectGoKit

/// Keeps widgets, Siri, Shortcuts and the Watch in step with the app.
@MainActor
enum WidgetBridge {
    /// Moves drinks logged from a widget or Siri into the real store, which
    /// also mirrors them to Apple Health.
    static func ingestPendingWater(into hydration: HydrationStore) {
        #if DEBUG
        if LaunchFixtures.isActive { return }
        #endif
        for item in SharedStore.takePendingWater() {
            hydration.log(millilitres: item.millilitres, at: item.date)
        }
    }

    /// The state widgets should show. `updatedAt` is left fixed so two
    /// snapshots with the same numbers compare equal.
    static func snapshot(preferences: Preferences, activity: ActivityStore, hydration: HydrationStore, plans: PlanStore, scores: ScoresStore) -> WidgetSnapshot {
        let today = activity.today
        let streak = StreakCalculator.summarise(
            completedDays: StreakCalculator.completedDays(values: activity.dailySteps, goals: preferences.snapshot.stepGoals),
            today: today
        )
        let planTarget = plans.current.flatMap { $0.status == .active ? $0.schedule.target(on: today) : nil }
        let day = scores.days[today]
        let recovery: Int? = day?.recovery?.value
        let learning: Int = if case .learning(let days) = scores.recoveryState { days } else { 0 }
        let brief = scores.hasLoaded ? ScoreCopy.brief(scores.brief, recovery: recovery, learningDays: learning).title : nil
        return WidgetSnapshot(
            day: today,
            steps: activity.todaySteps,
            stepGoal: preferences.stepGoal(on: today),
            waterMillilitres: hydration.total(on: today),
            waterGoal: preferences.waterGoal(on: today),
            streak: streak.current,
            streakAtRisk: streak.isAtRiskToday,
            planTarget: planTarget,
            themeID: preferences.snapshot.themeID.rawValue,
            volumeUnit: preferences.snapshot.volumeUnit,
            updatedAt: .distantPast,
            sleepScore: day?.sleep?.value,
            recoveryScore: recovery,
            strainScore: day?.strain?.value,
            brief: brief
        )
    }

    static func publish(_ snapshot: WidgetSnapshot) {
        #if DEBUG
        // Fixture numbers must never reach real widgets or a paired Watch.
        if LaunchFixtures.isActive { return }
        #endif
        var stamped = snapshot
        stamped.updatedAt = .now
        SharedStore.save(stamped)
        WidgetCenter.shared.reloadAllTimelines()
        PhoneWatchLink.shared.send(WatchSettings(
            stepGoal: snapshot.stepGoal,
            waterGoal: snapshot.waterGoal,
            volumeUnit: snapshot.volumeUnit,
            themeID: snapshot.themeID,
            scoresDay: snapshot.day,
            sleepScore: snapshot.sleepScore,
            recoveryScore: snapshot.recoveryScore,
            strainScore: snapshot.strainScore,
            brief: snapshot.brief
        ))
    }
}
