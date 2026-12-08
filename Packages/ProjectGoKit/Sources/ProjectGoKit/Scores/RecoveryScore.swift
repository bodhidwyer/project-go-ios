import Foundation

/// How ready the body looks today, 1 to 99.
///
/// It compares this morning's heart rate variability and resting heart rate
/// with the person's own recent baseline, not with population norms, so a
/// naturally low HRV doesn't mean a permanently low score. Last night's
/// sleep score nudges it. Until there are enough baseline days the score
/// stays empty and the app says it's still learning.
public struct RecoveryScore: Equatable, Sendable {
    public let value: Int
    public let contributors: [ScoreContributor]
    /// HRV against baseline as a ratio (1.1 means 10% above usual).
    public let hrvRatio: Double?
    /// Resting heart rate minus baseline, in beats per minute.
    public let restingDelta: Double?

    public static let minimumBaselineDays = 5

    public enum Calibration: Equatable, Sendable {
        case ready(RecoveryScore)
        /// Days of data so far, out of `minimumBaselineDays`.
        case learning(daysSoFar: Int)
        case noData
    }

    /// - Parameters:
    ///   - hrv: today's HRV (SDNN, milliseconds), if any.
    ///   - restingHeartRate: today's resting heart rate, if any.
    ///   - hrvBaseline: the last 30 or so days of daily HRV, excluding today.
    ///   - restingBaseline: the same for resting heart rate.
    public static func evaluate(
        hrv: Double?, restingHeartRate: Double?,
        hrvBaseline: [Double], restingBaseline: [Double],
        sleepScore: Int?
    ) -> Calibration {
        guard hrv != nil || restingHeartRate != nil else { return .noData }
        let usableHRV = hrv.flatMap { hrvBaseline.count >= minimumBaselineDays && $0 > 0 ? $0 : nil }
        let usableRHR = restingHeartRate.flatMap { restingBaseline.count >= minimumBaselineDays ? $0 : nil }
        guard usableHRV != nil || usableRHR != nil else {
            let days = hrv != nil ? hrvBaseline.count : restingBaseline.count
            return .learning(daysSoFar: min(days, minimumBaselineDays - 1))
        }

        var parts: [(ScoreContributor.Kind, Double, Double)] = [] // kind, z, weight
        var ratio: Double?
        var delta: Double?
        if let today = usableHRV {
            let logs = hrvBaseline.filter { $0 > 0 }.map(log)
            let sd = max(ScoreMath.standardDeviation(logs), 0.05)
            let z = (log(today) - ScoreMath.mean(logs)) / sd
            parts.append((.heartRateVariability, z, 0.6))
            ratio = today / exp(ScoreMath.mean(logs))
        }
        if let today = usableRHR {
            let sd = max(ScoreMath.standardDeviation(restingBaseline), 1.5)
            let mean = ScoreMath.mean(restingBaseline)
            parts.append((.restingHeartRate, -(today - mean) / sd, 0.25))
            delta = today - mean
        }
        if let sleepScore {
            parts.append((.previousSleep, (Double(sleepScore) - 70) / 15, 0.15))
        }

        let weight = parts.reduce(0) { $0 + $1.2 }
        let combined = parts.reduce(0) { $0 + ScoreMath.clamp($1.1, -3, 3) * $1.2 } / weight
        // A typical day lands in the low 60s; two deviations up is in the 90s.
        let raw = 100 / (1 + exp(-(1.1 * combined + 0.5)))
        let value = Int(ScoreMath.clamp(raw.rounded(), 1, 99))
        let contributors = parts.map {
            ScoreContributor(kind: $0.0, quality: ScoreMath.clamp(($0.1 + 2) / 4), weight: $0.2 / weight)
        }
        return .ready(RecoveryScore(value: value, contributors: contributors, hrvRatio: ratio, restingDelta: delta))
    }
}
