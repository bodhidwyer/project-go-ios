import Foundation
import WidgetKit
import StrideShared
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
    static func snapshot(preferences: Preferences, activity: ActivityStore, hydration: HydrationStore, plans: PlanStore, scores: ScoresStore, isPlus: Bool) -> WidgetSnapshot {
        StrideShared.defaults?.set(preferences.snapshot.widgetRefreshMinutes, forKey: StrideShared.widgetRefreshMinutesKey)
        StrideShared.defaults?.set(preferences.snapshot.widgetAppearance.rawValue, forKey: StrideShared.widgetAppearanceKey)
        StrideShared.defaults?.set(preferences.snapshot.widgetDetailMetrics.map(\.rawValue), forKey: StrideShared.widgetMetricsKey)
        StrideShared.defaults?.set(preferences.snapshot.volumeUnit.rawValue, forKey: StrideShared.widgetVolumeUnitKey)
        StrideShared.defaults?.set(preferences.snapshot.distanceUnit.rawValue, forKey: StrideShared.widgetDistanceUnitKey)
        let today = activity.today
        let streak = activity.streak(goalForDay: preferences.stepGoal(on:), graceDay: preferences.snapshot.streakGraceAppliedTo)
        let planTarget = plans.active?.schedule.target(on: today)
        let day = scores.days[today]
        let recovery: Int? = day?.recovery?.value
        let learning: Int = if case .learning(let days) = scores.recoveryState { days } else { 0 }
        let brief = scores.hasLoaded ? ScoreCopy.brief(scores.brief, recovery: recovery, learningDays: learning).title : nil
        let recentRange = today.adding(days: -6)...today
        let recentSteps = activity.dailySteps.filter { recentRange.contains($0.key) }.values
        let averageSteps = recentSteps.isEmpty ? nil : Int((recentSteps.reduce(0, +) / Double(recentSteps.count)).rounded())
        let weekSteps: [Int?] = (0..<7).map { offset in
            activity.steps(on: today.adding(days: offset - 6)).map { Int($0.rounded()) }
        }
        // Whole beats, so tiny changes don't resend everything to the Watch.
        let knowsResting = day?.restingHeartRate != nil || scores.restingBaseline != nil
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
            brief: brief,
            distanceMetres: activity.todayDistanceMetres.map { Int($0.rounded()) },
            activeEnergyKilocalories: activity.todayEnergy.map { Int($0.rounded()) },
            flights: activity.todayFlights.map { Int($0.rounded()) },
            averageSteps: averageSteps,
            isPlus: isPlus,
            weekSteps: weekSteps,
            restingHeartRate: scores.hasLoaded ? scores.restingHeartRate(on: today).rounded() : nil,
            maxHeartRate: scores.hasLoaded ? scores.maxHeartRate.rounded() : nil,
            heartRateIsEstimated: scores.hasLoaded ? (scores.maxHeartRateIsGuess || !knowsResting) : nil
        )
    }

    /// The last snapshot handed out. The open app and a background refresh
    /// can both publish the same numbers, and every widget reload made in
    /// the background counts against a daily budget.
    private static var lastPublished: WidgetSnapshot?

    static func publish(_ snapshot: WidgetSnapshot) {
        #if DEBUG
        // Fixture numbers must never reach real widgets or a paired Watch.
        if LaunchFixtures.isActive { return }
        #endif
        guard snapshot != lastPublished else { return }
        lastPublished = snapshot
        var stamped = snapshot
        stamped.updatedAt = .now
        SharedStore.save(stamped)
        // The Stride widget extension reads this smaller state (StrideShared).
        StrideWidgetState(
            steps: snapshot.steps.map { Int($0) },
            stepGoal: snapshot.stepGoal,
            waterMillilitres: Int(snapshot.waterMillilitres),
            waterGoal: Int(snapshot.waterGoal),
            streak: snapshot.streak,
            updatedAt: .now,
            distanceMetres: snapshot.distanceMetres,
            activeEnergyKilocalories: snapshot.activeEnergyKilocalories,
            flights: snapshot.flights,
            averageSteps: snapshot.averageSteps,
            isPlus: snapshot.isPlus,
            sleepScore: snapshot.sleepScore,
            recoveryScore: snapshot.recoveryScore,
            strainScore: snapshot.strainScore,
            brief: snapshot.brief,
            weekSteps: snapshot.weekSteps
        ).save()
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
            brief: snapshot.brief,
            isPlus: snapshot.isPlus,
            streak: snapshot.streak,
            restingHeartRate: snapshot.restingHeartRate,
            maxHeartRate: snapshot.maxHeartRate,
            heartRateIsEstimated: snapshot.heartRateIsEstimated
        ))
    }
}
