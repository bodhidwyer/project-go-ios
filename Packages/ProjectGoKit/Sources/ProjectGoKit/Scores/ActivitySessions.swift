import Foundation

/// A stretch of raised heart rate long enough to count as a walk, run or
/// workout. Found from heart rate alone, so it works for activity the
/// person never started a workout for.
public struct ActivitySession: Equatable, Sendable, Identifiable {
    public let start: Date
    public let end: Date
    public let averageBPM: Double
    public let peakBPM: Double
    /// Training impulse for just this session (see `StrainScore`).
    public let trimp: Double

    public var id: Date { start }
    public var duration: TimeInterval { end.timeIntervalSince(start) }

    public enum Intensity: Sendable { case light, moderate, hard }

    /// Rough feel of the session from its average share of heart rate
    /// reserve, using the ACSM bands: under 40% light, 40 to 60% moderate,
    /// 60% and up vigorous.
    public func intensity(restingHeartRate: Double, maxHeartRate: Double) -> Intensity {
        let reserve = max(maxHeartRate - restingHeartRate, 1)
        let fraction = (averageBPM - restingHeartRate) / reserve
        switch fraction {
        case 0.6...: return .hard
        case 0.4..<0.6: return .moderate
        default: return .light
        }
    }
}

public enum ActivitySessions {
    /// Readings at or above this share of heart rate reserve count as active.
    static let threshold = 0.4
    /// A dip shorter than this doesn't end a session (traffic lights, stairs).
    static let allowedGap: TimeInterval = 4 * 60
    /// Shorter bursts are ignored.
    static let minimumDuration: TimeInterval = 8 * 60

    public static func detect(points: [HeartRatePoint], restingHeartRate: Double, maxHeartRate: Double) -> [ActivitySession] {
        let reserve = maxHeartRate - restingHeartRate
        guard reserve > 20 else { return [] }
        let sorted = points.sorted { $0.date < $1.date }
        var sessions: [ActivitySession] = []
        var current: [HeartRatePoint] = []

        func close() {
            defer { current = [] }
            guard let first = current.first, let last = current.last else { return }
            let end = last.date.addingTimeInterval(60)
            guard end.timeIntervalSince(first.date) >= minimumDuration else { return }
            let bpms = current.map(\.bpm)
            let trimp = current.reduce(0.0) { total, point in
                let fraction = min(max((point.bpm - restingHeartRate) / reserve, 0), 1.1)
                return total + fraction * 0.64 * exp(1.92 * fraction)
            }
            sessions.append(ActivitySession(
                start: first.date, end: end,
                averageBPM: bpms.reduce(0, +) / Double(bpms.count),
                peakBPM: bpms.max() ?? 0,
                trimp: trimp
            ))
        }

        for point in sorted {
            let active = (point.bpm - restingHeartRate) / reserve >= threshold
            if active {
                if let last = current.last, point.date.timeIntervalSince(last.date) > allowedGap { close() }
                current.append(point)
            } else if let last = current.last, point.date.timeIntervalSince(last.date) > allowedGap {
                close()
            }
        }
        close()
        return sessions
    }
}
