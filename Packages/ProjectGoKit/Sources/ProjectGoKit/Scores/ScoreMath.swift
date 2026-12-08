import Foundation

/// One input to a score, shown on detail screens so people can see why a
/// number is what it is.
public struct ScoreContributor: Equatable, Sendable, Identifiable {
    public enum Kind: String, Sendable {
        case sleepDuration, sleepEfficiency, restorativeSleep, sleepConsistency
        case heartRateVariability, restingHeartRate, previousSleep
    }

    public let kind: Kind
    /// 0...1 where 1 is as good as it gets.
    public let quality: Double
    public let weight: Double

    public var id: Kind { kind }
}

enum ScoreMath {
    static func clamp(_ value: Double, _ lower: Double = 0, _ upper: Double = 1) -> Double {
        min(upper, max(lower, value))
    }

    static func weightedScore(_ parts: [ScoreContributor]) -> Int? {
        let total = parts.reduce(0) { $0 + $1.weight }
        guard total > 0 else { return nil }
        let value = parts.reduce(0) { $0 + $1.quality * $1.weight } / total
        return Int((value * 100).rounded())
    }

    static func mean(_ values: [Double]) -> Double {
        values.reduce(0, +) / Double(max(values.count, 1))
    }

    static func standardDeviation(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let m = mean(values)
        let variance = values.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(values.count - 1)
        return variance.squareRoot()
    }

    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }
}
