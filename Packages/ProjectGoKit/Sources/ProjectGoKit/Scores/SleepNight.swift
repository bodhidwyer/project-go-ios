import Foundation

/// One sleep stage as Apple Health reports it.
public enum SleepStage: String, Codable, Sendable, CaseIterable {
    case inBed, awake, asleep, core, deep, rem

    /// Higher wins when two sources overlap. A Watch that saw deep sleep
    /// beats a phone that only knew you were in bed.
    var priority: Int {
        switch self {
        case .inBed: 0
        case .awake: 1
        case .asleep: 2
        case .core: 3
        case .rem: 4
        case .deep: 5
        }
    }

    public var isAsleep: Bool {
        switch self {
        case .asleep, .core, .deep, .rem: true
        case .inBed, .awake: false
        }
    }
}

public struct SleepSegment: Equatable, Codable, Sendable {
    public var start: Date
    public var end: Date
    public var stage: SleepStage

    public init(start: Date, end: Date, stage: SleepStage) {
        self.start = start
        self.end = end
        self.stage = stage
    }

    public var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
}

/// A night of sleep, de-duplicated across sources and assigned to the day
/// the person woke up on.
public struct SleepNight: Equatable, Sendable {
    /// Non-overlapping segments in time order.
    public let segments: [SleepSegment]
    public let day: DayKey

    public init(day: DayKey, segments: [SleepSegment]) {
        self.day = day
        self.segments = segments
    }

    public func duration(of stage: SleepStage) -> TimeInterval {
        segments.filter { $0.stage == stage }.reduce(0) { $0 + $1.duration }
    }

    public var asleep: TimeInterval {
        segments.filter(\.stage.isAsleep).reduce(0) { $0 + $1.duration }
    }

    public var awake: TimeInterval { duration(of: .awake) }

    /// First moment asleep.
    public var bedtime: Date? { segments.first(where: \.stage.isAsleep)?.start }
    /// Last moment asleep.
    public var wakeTime: Date? { segments.last(where: \.stage.isAsleep)?.end }

    /// True when the source recorded stages, not only "asleep".
    public var hasStages: Bool {
        segments.contains { [.core, .deep, .rem].contains($0.stage) }
    }

    /// Asleep time divided by the time between first falling asleep and
    /// last waking. Awake gaps in the middle pull it down.
    public var efficiency: Double? {
        guard let bed = bedtime, let wake = wakeTime else { return nil }
        let span = wake.timeIntervalSince(bed)
        guard span > 0 else { return nil }
        return min(1, asleep / span)
    }

    /// Builds the night that ends on `day`: everything that starts between
    /// noon the day before and noon on `day`. Overlaps from different
    /// sources are flattened, keeping the most specific stage.
    public static func build(from raw: [SleepSegment], wakingOn day: DayKey, calendar: Calendar = .current) -> SleepNight? {
        let dayStart = day.startDate(in: calendar)
        guard let windowEnd = calendar.date(byAdding: .hour, value: 12, to: dayStart),
              let windowStart = calendar.date(byAdding: .hour, value: -12, to: dayStart) else { return nil }
        let inWindow = raw.filter { $0.start >= windowStart && $0.start < windowEnd && $0.duration > 0 }
        let flat = flatten(inWindow)
        guard flat.contains(where: \.stage.isAsleep) else { return nil }
        return SleepNight(day: day, segments: flat)
    }

    static func flatten(_ raw: [SleepSegment]) -> [SleepSegment] {
        let edges = Set(raw.flatMap { [$0.start, $0.end] }).sorted()
        guard edges.count > 1 else { return [] }
        var result: [SleepSegment] = []
        for (lower, upper) in zip(edges, edges.dropFirst()) {
            let covering = raw.filter { $0.start <= lower && $0.end >= upper }
            guard let best = covering.max(by: { $0.stage.priority < $1.stage.priority }) else { continue }
            if var last = result.last, last.stage == best.stage, last.end == lower {
                last.end = upper
                result[result.count - 1] = last
            } else {
                result.append(SleepSegment(start: lower, end: upper, stage: best.stage))
            }
        }
        return result
    }
}
