import Foundation
import ProjectGoKit

/// Today's numbers as plain lines, for the on-device model. The coach, the
/// Today read and score explanations all describe the day from this, so
/// they never disagree about what the numbers are.
@MainActor
enum HealthSummary {
    /// - Parameter includeTime: the coach wants the time of day; cards that
    ///   cache their text leave it out so it doesn't change every minute.
    static func today(preferences: Preferences, activity: ActivityStore, hydration: HydrationStore, scores: ScoresStore, includeTime: Bool = true) -> String {
        let today = scores.todayScores
        var lines: [String] = []
        lines.append("Date: \(Date.now.formatted(date: .complete, time: includeTime ? .shortened : .omitted))")
        if let steps = activity.todaySteps { lines.append("Steps so far: \(Int(steps)) of a \(preferences.stepGoal()) goal") }
        let water = hydration.total(on: DayKey(.now))
        lines.append("Water so far: \(Int(water)) ml of a \(Int(preferences.waterGoal())) ml goal")
        if let sleep = today.sleep, let night = today.night {
            lines.append("Sleep score: \(sleep.value)/100, asleep \(ScoreCopy.duration(night.asleep)) (need \(ScoreCopy.duration(sleep.need)))")
            if night.hasStages {
                lines.append("Deep \(ScoreCopy.duration(night.duration(of: .deep))), REM \(ScoreCopy.duration(night.duration(of: .rem))), awake \(ScoreCopy.duration(night.awake))")
            }
        } else {
            lines.append("Sleep: no data for last night")
        }
        switch scores.recoveryState {
        case .ready(let score): lines.append("Recovery: \(score.value)/99, target strain \(DailyBrief.targetStrain(recovery: score.value).lowerBound) to \(DailyBrief.targetStrain(recovery: score.value).upperBound)")
        case .learning(let days): lines.append("Recovery: still learning the baseline (\(days) of \(RecoveryScore.minimumBaselineDays) days)")
        case .noData: lines.append("Recovery: no heart data")
        }
        if let hrv = today.hrv { lines.append("HRV: \(Int(hrv)) ms" + (scores.hrvBaseline.map { ", usual \(Int($0)) ms" } ?? "")) }
        if let rhr = today.restingHeartRate { lines.append("Resting heart rate: \(Int(rhr)) bpm" + (scores.restingBaseline.map { ", usual \(Int($0)) bpm" } ?? "")) }
        if let strain = today.strain {
            lines.append("Strain so far: \(strain.value)/100; zone minutes 1-5: \(strain.zoneMinutes.map { String(Int($0)) }.joined(separator: ", "))")
        }
        return lines.joined(separator: "\n")
    }
}
