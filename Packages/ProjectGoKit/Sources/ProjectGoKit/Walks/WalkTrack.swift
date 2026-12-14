import Foundation

/// One location fix from a walk recorded on the iPhone. Plain values only,
/// so the rules below can run without Core Location.
public struct RouteSample: Codable, Sendable, Equatable {
    public var latitude: Double
    public var longitude: Double
    /// Metres. Core Location reports a negative value for a fix it can't trust.
    public var horizontalAccuracy: Double
    public var timestamp: Date

    public init(latitude: Double, longitude: Double, horizontalAccuracy: Double, timestamp: Date) {
        self.latitude = latitude
        self.longitude = longitude
        self.horizontalAccuracy = horizontalAccuracy
        self.timestamp = timestamp
    }
}

/// A finished kilometre or mile.
public struct WalkSplit: Codable, Sendable, Equatable, Identifiable {
    /// 1 for the first kilometre or mile.
    public var number: Int
    /// Seconds of walking (pauses left out) this split took.
    public var duration: TimeInterval
    /// Seconds of walking from the start to the end of this split.
    public var endsAt: TimeInterval

    public var id: Int { number }

    public init(number: Int, duration: TimeInterval, endsAt: TimeInterval) {
        self.number = number
        self.duration = duration
        self.endsAt = endsAt
    }
}

/// Turns raw location fixes into a clean route, a distance and splits.
///
/// GPS on a phone wanders. A fix is kept only when it is accurate enough,
/// far enough from the last kept fix to be movement rather than drift, and
/// not so far that it would mean walking faster than anyone walks. Time is
/// the walk's active time, which the caller passes in, so pauses never
/// count towards a split.
public struct WalkTrack: Sendable, Equatable {
    /// Fixes worse than this are dropped.
    public static let worstAccuracy: Double = 25
    /// Movement under this is treated as drift while standing still.
    public static let smallestStep: Double = 4
    /// Faster than this between two fixes is a GPS jump, not a walk or a jog
    /// (about 22 km/h).
    public static let fastestSpeed: Double = 6

    public let unit: DistanceUnit
    public private(set) var route: [RouteSample] = []
    public private(set) var distanceMetres: Double = 0
    public private(set) var splits: [WalkSplit] = []

    private var lastElapsed: TimeInterval = 0
    /// After a pause the next fix starts a new segment, so the gap isn't
    /// counted as distance.
    private var startsNewSegment = true

    public init(unit: DistanceUnit) {
        self.unit = unit
    }

    /// Metres in one kilometre or one mile.
    public var splitLength: Double {
        switch unit {
        case .kilometres: 1_000
        case .miles: DistanceUnit.metresPerMile
        }
    }

    /// Adds a fix taken `elapsed` seconds into the walk (active time).
    /// Returns the split that this fix finished, if any.
    @discardableResult
    public mutating func add(_ sample: RouteSample, elapsed: TimeInterval) -> WalkSplit? {
        guard sample.horizontalAccuracy >= 0, sample.horizontalAccuracy <= Self.worstAccuracy else { return nil }
        guard let last = route.last, !startsNewSegment else {
            route.append(sample)
            startsNewSegment = false
            lastElapsed = max(lastElapsed, elapsed)
            return nil
        }
        let step = Self.metres(from: last, to: sample)
        guard step >= Self.smallestStep else { return nil }
        let seconds = sample.timestamp.timeIntervalSince(last.timestamp)
        if seconds > 0, step / seconds > Self.fastestSpeed { return nil }
        if seconds <= 0, step > Self.fastestSpeed { return nil }

        let before = distanceMetres
        let startElapsed = lastElapsed
        let endElapsed = max(elapsed, startElapsed)
        distanceMetres += step
        route.append(sample)
        lastElapsed = endElapsed

        // A single step can't cross more than one split at walking speed,
        // but the loop keeps it right if fixes arrive far apart.
        var finished: WalkSplit?
        while distanceMetres >= Double(splits.count + 1) * splitLength {
            let mark = Double(splits.count + 1) * splitLength
            let share = (mark - before) / (distanceMetres - before)
            let crossedAt = startElapsed + (endElapsed - startElapsed) * share
            let previousEnd = splits.last?.endsAt ?? 0
            let split = WalkSplit(number: splits.count + 1, duration: max(0, crossedAt - previousEnd), endsAt: crossedAt)
            splits.append(split)
            finished = split
        }
        return finished
    }

    /// Call when the walk resumes after a pause.
    public mutating func resume() {
        startsNewSegment = true
    }

    /// Distance in the walk's unit, for display.
    public var distanceInUnit: Double { unit.fromMetres(distanceMetres) }

    /// Great-circle distance in metres (haversine, mean Earth radius).
    public static func metres(from a: RouteSample, to b: RouteSample) -> Double {
        let radius = 6_371_008.8
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let dLat = lat2 - lat1
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * radius * asin(min(1, sqrt(h)))
    }
}

/// Pace and the words Stride speaks during a walk.
public enum WalkPace {
    /// Seconds per kilometre or mile, or nil before there's enough distance
    /// to mean anything (50 m).
    public static func secondsPerUnit(metres: Double, seconds: TimeInterval, unit: DistanceUnit) -> Double? {
        guard metres >= 50, seconds > 0 else { return nil }
        let units = unit.fromMetres(metres)
        return seconds / units
    }

    /// "12:05" for 725 seconds. Paces over 99 minutes show as nil, because a
    /// number that slow is someone standing still.
    public static func clock(_ seconds: Double?) -> String? {
        guard let seconds, seconds.isFinite, seconds > 0, seconds < 99 * 60 else { return nil }
        let whole = Int(seconds.rounded())
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }

    /// "12 minutes 5 seconds", "1 hour 2 minutes", "45 seconds".
    public static func spoken(_ seconds: TimeInterval) -> String {
        let whole = max(0, Int(seconds.rounded()))
        let hours = whole / 3_600
        let minutes = (whole % 3_600) / 60
        let secs = whole % 60
        var parts: [String] = []
        if hours > 0 { parts.append(hours == 1 ? "1 hour" : "\(hours) hours") }
        if minutes > 0 { parts.append(minutes == 1 ? "1 minute" : "\(minutes) minutes") }
        if secs > 0 && hours == 0 { parts.append(secs == 1 ? "1 second" : "\(secs) seconds") }
        return parts.isEmpty ? "0 seconds" : parts.joined(separator: " ")
    }

    /// What Stride says at the end of a split, for example
    /// "2 kilometres. That one took 11 minutes 40 seconds. Total time 23 minutes 10 seconds."
    public static func announcement(for split: WalkSplit, unit: DistanceUnit) -> String {
        let name: String
        switch unit {
        case .kilometres: name = split.number == 1 ? "1 kilometre" : "\(split.number) kilometres"
        case .miles: name = split.number == 1 ? "1 mile" : "\(split.number) miles"
        }
        return "\(name). That one took \(spoken(split.duration)). Total time \(spoken(split.endsAt))."
    }
}
