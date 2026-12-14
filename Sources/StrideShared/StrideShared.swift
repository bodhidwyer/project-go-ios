import Foundation

/// Identifiers shared by the app and its extensions (widget, Live Activity,
/// share extension). They must match xtool.yml and the entitlements files.
public enum StrideShared {
    public static let appName = "Stride"
    /// App Group: lets the app, widget and share extension read the same
    /// small store. Needs the App Groups capability on every bundle ID.
    public static let appGroup: String = {
        // xtool's development signing prefixes IDs (XTL-<team>.dev.projectgo.stride)
        // and registers the App Group as group.<that prefix>. Deriving the group
        // from the running bundle ID matches both that and the App Store
        // build (group.dev.projectgo.stride), for the app and every extension.
        let fallback = "group.dev.projectgo.stride"
        guard let id = Bundle.main.bundleIdentifier,
              let range = id.range(of: "dev.projectgo.stride") else { return fallback }
        return "group." + id[..<range.upperBound]
    }()
    public static let urlScheme = "stride"

    /// Opens a screen in the app, e.g. `stride://today`.
    public static func url(_ host: String) -> URL {
        URL(string: "\(urlScheme)://\(host)")!
    }

    /// The app-group defaults hold settings, coach history and water not yet
    /// in Health. They go into the person's own iPhone backups, so moving to
    /// a new phone keeps them. Builds before December 2026 excluded the
    /// container; this clears that flag once per launch.
    private static let backupIncluded: Bool = {
        guard var container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
            return false
        }
#if canImport(Darwin)
        do {
            var values = URLResourceValues()
            values.isExcludedFromBackup = false
            try container.setResourceValues(values)
            return true
        } catch {
            return false
        }
#else
        return false
#endif
    }()

    public static var defaults: UserDefaults? {
        _ = backupIncluded
        return UserDefaults(suiteName: appGroup)
    }
    public static let widgetRefreshMinutesKey = "widget.refresh.minutes.v1"
    public static let widgetAppearanceKey = "widget.appearance.v1"
    public static let widgetMetricsKey = "widget.metrics.v1"
    public static let widgetVolumeUnitKey = "widget.volume-unit.v1"
    public static let widgetDistanceUnitKey = "widget.distance-unit.v1"
}

/// The few numbers the Home Screen, Lock Screen and Control Center widgets
/// show. The app writes it whenever today's numbers change; widgets only
/// read. Fields added after the first release are optional so an older
/// saved state still decodes.
public struct StrideWidgetState: Codable, Equatable, Sendable {
    public var steps: Int?
    public var stepGoal: Int
    public var waterMillilitres: Int
    public var waterGoal: Int
    public var streak: Int
    public var updatedAt: Date
    public var distanceMetres: Int?
    public var activeEnergyKilocalories: Int?
    public var flights: Int?
    public var averageSteps: Int?
    /// Whether Stride Plus is unlocked. Plus widgets show a lock otherwise.
    public var isPlus: Bool?
    public var sleepScore: Int?
    public var recoveryScore: Int?
    public var strainScore: Int?
    /// The day's one-line read, such as "Well recovered".
    public var brief: String?
    /// Steps for the last seven days, oldest first, today last. `nil`
    /// entries are days with no data.
    public var weekSteps: [Int?]?

    public init(
        steps: Int?, stepGoal: Int, waterMillilitres: Int, waterGoal: Int, streak: Int, updatedAt: Date,
        distanceMetres: Int? = nil, activeEnergyKilocalories: Int? = nil, flights: Int? = nil, averageSteps: Int? = nil,
        isPlus: Bool? = nil, sleepScore: Int? = nil, recoveryScore: Int? = nil, strainScore: Int? = nil,
        brief: String? = nil, weekSteps: [Int?]? = nil
    ) {
        self.steps = steps
        self.stepGoal = stepGoal
        self.waterMillilitres = waterMillilitres
        self.waterGoal = waterGoal
        self.streak = streak
        self.updatedAt = updatedAt
        self.distanceMetres = distanceMetres
        self.activeEnergyKilocalories = activeEnergyKilocalories
        self.flights = flights
        self.averageSteps = averageSteps
        self.isPlus = isPlus
        self.sleepScore = sleepScore
        self.recoveryScore = recoveryScore
        self.strainScore = strainScore
        self.brief = brief
        self.weekSteps = weekSteps
    }

    public static let empty = StrideWidgetState(steps: nil, stepGoal: 8_000, waterMillilitres: 0, waterGoal: 2_000, streak: 0, updatedAt: .distantPast)

    /// Step progress, 0...1.
    public var stepFraction: Double {
        guard let steps, stepGoal > 0 else { return 0 }
        return min(Double(steps) / Double(stepGoal), 1)
    }

    /// Water progress, 0...1.
    public var waterFraction: Double {
        guard waterGoal > 0 else { return 0 }
        return min(Double(waterMillilitres) / Double(waterGoal), 1)
    }

    /// True when the numbers are from today.
    public func isFromToday(calendar: Calendar = .current) -> Bool {
        calendar.isDateInToday(updatedAt)
    }

    /// The state as it applies now: a state saved on an earlier day keeps
    /// its goals, streak and Plus flag but drops that day's numbers.
    public func current(calendar: Calendar = .current) -> StrideWidgetState {
        guard !isFromToday(calendar: calendar) else { return self }
        var copy = self
        copy.steps = nil
        copy.waterMillilitres = 0
        copy.sleepScore = nil
        copy.recoveryScore = nil
        copy.strainScore = nil
        copy.brief = nil
        copy.distanceMetres = nil
        copy.activeEnergyKilocalories = nil
        copy.flights = nil
        return copy
    }

    private static let key = "stride.widget.state.v1"

    public static func load() -> StrideWidgetState {
        guard let data = StrideShared.defaults?.data(forKey: key),
              let state = try? JSONDecoder().decode(StrideWidgetState.self, from: data) else { return .empty }
        return state
    }

    public func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        StrideShared.defaults?.set(data, forKey: Self.key)
    }
}

/// Water logged from a widget button or the Control Center control while
/// the app wasn't running. Same key and JSON shape as the app's own queue
/// (SharedStore in Sources/Stride/Shared), so the app picks these up with
/// everything else the next time it's active.
public enum StridePendingWater {
    private struct Item: Codable {
        let id: UUID
        let millilitres: Double
        let date: Date
    }

    private static let key = "water.pending.v1"

    public static func enqueue(millilitres: Double, at date: Date = .now) {
        let defaults = StrideShared.defaults
        var queue: [Item] = []
        if let data = defaults?.data(forKey: key), let saved = try? JSONDecoder().decode([Item].self, from: data) {
            queue = saved
        }
        queue.append(Item(id: UUID(), millilitres: millilitres, date: date))
        if let data = try? JSONEncoder().encode(queue) {
            defaults?.set(data, forKey: key)
        }
        // Count it on the widget straight away.
        var state = StrideWidgetState.load().current()
        state.waterMillilitres += Int(millilitres.rounded())
        state.updatedAt = .now
        state.save()
    }
}

/// Text, links and images shared into Stride from other apps through the
/// share extension. The app shows them under Tools > Shared with Stride.
public struct SharedInboxItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var text: String
    public var receivedAt: Date

    public init(id: UUID = UUID(), text: String, receivedAt: Date = .now) {
        self.id = id
        self.text = text
        self.receivedAt = receivedAt
    }
}

public enum SharedInbox {
    private static let key = "stride.inbox.v1"
    private static let limit = 50

    public static func load() -> [SharedInboxItem] {
        guard let data = StrideShared.defaults?.data(forKey: key),
              let items = try? JSONDecoder().decode([SharedInboxItem].self, from: data) else { return [] }
        return items
    }

    public static func append(_ item: SharedInboxItem) {
        var items = load()
        items.insert(item, at: 0)
        save(Array(items.prefix(limit)))
    }

    public static func clear() { save([]) }

    private static func save(_ items: [SharedInboxItem]) {
        guard let data = try? JSONEncoder().encode(items) else { return }
        StrideShared.defaults?.set(data, forKey: key)
    }
}
