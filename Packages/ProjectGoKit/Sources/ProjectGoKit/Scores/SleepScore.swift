import Foundation

/// A 0 to 100 score for one night.
///
/// Duration carries half the weight because it matters most. Efficiency,
/// the share of deep and REM sleep, and how close bedtime was to the usual
/// one make up the rest. A part with no data (no stages from an iPhone-only
/// night, or too few past nights for consistency) drops out and the
/// remaining weights are rescaled.
public struct SleepScore: Equatable, Sendable {
    public let value: Int
    public let contributors: [ScoreContributor]
    public let asleep: TimeInterval
    public let need: TimeInterval

    public static let defaultNeed: TimeInterval = 8 * 3_600
    /// Deep plus REM as a share of sleep that counts as full marks.
    static let restorativeTarget = 0.40
    /// Bedtime this far from the usual one scores zero for consistency.
    static let consistencyTolerance: TimeInterval = 90 * 60

    public init?(night: SleepNight, previousNights: [SleepNight], need: TimeInterval = SleepScore.defaultNeed, calendar: Calendar = .current) {
        let asleep = night.asleep
        guard asleep > 0, need > 0 else { return nil }
        var parts: [ScoreContributor] = []

        // Under three hours scores nothing; reaching the need scores full.
        let floor: TimeInterval = 3 * 3_600
        parts.append(.init(kind: .sleepDuration, quality: ScoreMath.clamp((asleep - floor) / max(need - floor, 1)), weight: 0.5))

        if let efficiency = night.efficiency {
            parts.append(.init(kind: .sleepEfficiency, quality: ScoreMath.clamp((efficiency - 0.75) / 0.20), weight: 0.2))
        }

        if night.hasStages {
            let share = (night.duration(of: .deep) + night.duration(of: .rem)) / asleep
            parts.append(.init(kind: .restorativeSleep, quality: ScoreMath.clamp(share / Self.restorativeTarget), weight: 0.2))
        }

        if let bedtime = night.bedtime {
            let usual = previousNights.compactMap { $0.bedtime.map { Self.minutesFromNoon($0, calendar: calendar) } }
            if usual.count >= 3, let median = ScoreMath.median(usual) {
                let offset = abs(Self.minutesFromNoon(bedtime, calendar: calendar) - median) * 60
                parts.append(.init(kind: .sleepConsistency, quality: ScoreMath.clamp(1 - offset / Self.consistencyTolerance), weight: 0.1))
            }
        }

        guard let value = ScoreMath.weightedScore(parts) else { return nil }
        self.value = value
        self.contributors = parts
        self.asleep = asleep
        self.need = need
    }

    /// Minutes since the previous noon, so 23:30 and 00:30 sit an hour
    /// apart instead of 23 hours apart.
    static func minutesFromNoon(_ date: Date, calendar: Calendar) -> Double {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        return (minutes - 12 * 60 + 24 * 60).truncatingRemainder(dividingBy: 24 * 60)
    }
}
