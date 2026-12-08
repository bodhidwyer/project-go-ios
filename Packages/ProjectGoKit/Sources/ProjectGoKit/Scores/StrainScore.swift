import Foundation

/// A heart rate reading. From Health this is usually a one-minute average.
public struct HeartRatePoint: Equatable, Codable, Sendable {
    public var date: Date
    public var bpm: Double

    public init(date: Date, bpm: Double) {
        self.date = date
        self.bpm = bpm
    }
}

/// How hard the day was on the heart, 0 to 100.
///
/// It uses Banister's training impulse (TRIMP): every minute is weighted by
/// how far heart rate sat between resting and maximum, and the weighting
/// grows exponentially so hard minutes count for far more than easy ones.
/// Time below 30% of heart rate reserve is ignored so sitting at a desk
/// doesn't add up. The total is then squashed onto 0 to 100 so a long hard
/// session approaches 100 without passing it.
public struct StrainScore: Equatable, Sendable {
    public let value: Int
    public let trimp: Double
    /// Minutes in each of five heart rate zones (index 0 is zone 1).
    public let zoneMinutes: [Double]
    /// Running total by hour, for the "how the day built up" chart.
    public let hourly: [Date: Double]

    /// Gaps longer than this between readings are treated as missing data.
    static let maxGap: TimeInterval = 10 * 60
    static let reserveFloor = 0.3
    static let scale = 120.0
    /// Zone lower bounds as a share of heart rate reserve.
    public static let zoneBounds = [0.3, 0.5, 0.6, 0.7, 0.8]

    public init?(points: [HeartRatePoint], restingHeartRate: Double, maxHeartRate: Double, calendar: Calendar = .current) {
        let reserve = maxHeartRate - restingHeartRate
        guard reserve > 20, !points.isEmpty else { return nil }
        let sorted = points.sorted { $0.date < $1.date }
        var trimp = 0.0
        var zones = Array(repeating: 0.0, count: Self.zoneBounds.count)
        var hourly: [Date: Double] = [:]

        for (index, point) in sorted.enumerated() {
            let next = index + 1 < sorted.count ? sorted[index + 1].date : point.date.addingTimeInterval(60)
            let minutes = min(next.timeIntervalSince(point.date), Self.maxGap) / 60
            guard minutes > 0 else { continue }
            let fraction = ScoreMath.clamp((point.bpm - restingHeartRate) / reserve, 0, 1.1)
            guard fraction >= Self.reserveFloor else { continue }
            let impulse = minutes * fraction * 0.64 * exp(1.92 * fraction)
            trimp += impulse
            if let zone = Self.zoneBounds.lastIndex(where: { fraction >= $0 }) { zones[zone] += minutes }
            if let hour = calendar.dateInterval(of: .hour, for: point.date)?.start {
                hourly[hour, default: 0] += impulse
            }
        }

        self.trimp = trimp
        self.value = Self.score(forTRIMP: trimp)
        self.zoneMinutes = zones
        self.hourly = hourly
    }

    public static func score(forTRIMP trimp: Double) -> Int {
        Int((100 * (1 - exp(-trimp / scale))).rounded())
    }

    /// Tanaka's formula, which holds up better than 220 minus age.
    public static func estimatedMaxHeartRate(age: Int) -> Double {
        208 - 0.7 * Double(age)
    }
}
