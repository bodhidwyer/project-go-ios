import Foundation

/// Five heart rate zones worked out from heart rate reserve (the Karvonen
/// method): each zone starts at a share of the gap between resting and
/// maximum heart rate. They use the same bounds as the strain score, so a
/// zone 3 walk on the Watch is zone 3 in the day's strain breakdown too.
public struct HeartRateZones: Equatable, Codable, Sendable {
    public static let count = 5
    public static let zoneNumbers = 1...count

    public let resting: Double
    public let maximum: Double

    /// Nil when the two numbers can't belong to a real person, or sit so
    /// close together that the zones would be a few beats wide.
    public init?(resting: Double, maximum: Double) {
        guard (30...120).contains(resting), (100...240).contains(maximum), maximum - resting > 20 else { return nil }
        self.resting = resting
        self.maximum = maximum
    }

    /// Used before anything better is known: a resting 60 and a maximum
    /// of 190, which is Tanaka's estimate for someone about 25.
    public static let estimate = HeartRateZones(checkedResting: 60, maximum: 190)

    private init(checkedResting resting: Double, maximum: Double) {
        self.resting = resting
        self.maximum = maximum
    }

    public var reserve: Double { maximum - resting }

    /// The lowest heart rate in a zone, in beats per minute.
    public func lowerBound(of zone: Int) -> Double {
        let index = min(max(zone, 1), Self.count) - 1
        return resting + reserve * StrainScore.zoneBounds[index]
    }

    /// The zone a heart rate falls in, 1 to 5, or 0 below zone 1.
    public func zone(for bpm: Double) -> Int {
        // Compare in beats per minute against the same expression
        // `lowerBound(of:)` uses, so a reading exactly on a bound lands in
        // the zone it starts.
        Self.zoneNumbers.last { bpm >= lowerBound(of: $0) } ?? 0
    }

    /// Whole beats per minute for showing a zone, such as 118...130. Zones
    /// meet without a gap or an overlap; zone 5 runs up to the maximum.
    public func displayRange(of zone: Int) -> ClosedRange<Int> {
        let clamped = min(max(zone, 1), Self.count)
        let low = Int(lowerBound(of: clamped).rounded(.up))
        let high = clamped == Self.count
            ? Int(maximum.rounded())
            : Int(lowerBound(of: clamped + 1).rounded(.up)) - 1
        return low...max(low, high)
    }

    /// A short name for a zone, for labels.
    public static func name(of zone: Int) -> String {
        switch zone {
        case ...1: "Easy"
        case 2: "Steady"
        case 3: "Brisk"
        case 4: "Hard"
        default: "Peak"
        }
    }
}

/// Where heart rate sits against the target zone.
public enum ZoneDrift: String, Codable, Equatable, Sendable {
    case below, inZone, above
}

/// A tap on the wrist during a zone walk.
public enum ZoneCue: Equatable, Sendable {
    case speedUp, easeOff, backInZone
}

/// Decides when to tap the wrist during a zone walk. Heart rate wobbles, so
/// a cue only comes once you've been out of the target zone for `grace`
/// seconds, and the same cue doesn't repeat for `repeatAfter` seconds. A
/// slow start is normal, so there's no "speed up" during the warm-up.
public struct ZoneCoach: Equatable, Sendable {
    public let zones: HeartRateZones
    public let target: Int
    public var grace: TimeInterval = 20
    public var repeatAfter: TimeInterval = 60
    public var warmUp: TimeInterval = 180

    public private(set) var drift: ZoneDrift = .inZone
    private var startedAt: Date?
    private var outSince: Date?
    private var lastCue: Date?

    public init(zones: HeartRateZones, target: Int) {
        self.zones = zones
        self.target = min(max(target, 1), HeartRateZones.count)
    }

    public func drift(for bpm: Double) -> ZoneDrift {
        let zone = zones.zone(for: bpm)
        if zone < target { return .below }
        if zone > target { return .above }
        return .inZone
    }

    /// Feeds one reading and returns the cue to play, if one is due.
    public mutating func update(bpm: Double, at date: Date) -> ZoneCue? {
        if startedAt == nil { startedAt = date }
        let side = drift(for: bpm)
        if side != drift {
            let hadCue = lastCue != nil
            drift = side
            lastCue = nil
            outSince = side == .inZone ? nil : date
            return side == .inZone && hadCue ? .backInZone : nil
        }
        guard side != .inZone, let outSince, date.timeIntervalSince(outSince) >= grace else { return nil }
        if side == .below, let startedAt, date.timeIntervalSince(startedAt) < warmUp { return nil }
        if let lastCue, date.timeIntervalSince(lastCue) < repeatAfter { return nil }
        lastCue = date
        return side == .below ? .speedUp : .easeOff
    }
}

/// Adds up time in each zone from live readings. Each reading's zone counts
/// until the next reading, and a gap longer than `maxGap` (the sensor lost
/// contact) only counts `maxGap`.
public struct ZoneTally: Equatable, Sendable {
    public static let maxGap: TimeInterval = 15

    /// Index 0 is time below zone 1; 1 to 5 are the zones.
    public private(set) var seconds = Array(repeating: 0.0, count: HeartRateZones.count + 1)
    private var lastZone: Int?
    private var lastDate: Date?

    public init() {}

    public mutating func add(zone: Int, at date: Date) {
        let zone = min(max(zone, 0), HeartRateZones.count)
        if let lastZone, let lastDate {
            let gap = date.timeIntervalSince(lastDate)
            guard gap >= 0 else { return }
            seconds[lastZone] += min(gap, Self.maxGap)
        }
        lastZone = zone
        lastDate = date
    }

    public func seconds(in zone: Int) -> TimeInterval {
        seconds.indices.contains(zone) ? seconds[zone] : 0
    }

    public var total: TimeInterval { seconds.reduce(0, +) }
}
