import Foundation

/// Identifiers shared by the app and its extensions (widget, Live Activity,
/// share extension). They must match xtool.yml and the entitlements files.
public enum PulseShared {
    public static let appName = "Pulse"
    /// App Group: lets the app, widget and share extension read the same
    /// small store. Needs the App Groups capability on every bundle ID.
    public static let appGroup = "group.dev.projectgo.pulse"
    public static let urlScheme = "pulse"

    /// Opens a screen in the app, e.g. `pulse://today`.
    public static func url(_ host: String) -> URL {
        URL(string: "\(urlScheme)://\(host)")!
    }

    static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }
}

/// The few numbers the Home Screen widget shows. The app writes it whenever
/// today's numbers change; the widget only reads.
public struct PulseWidgetState: Codable, Equatable, Sendable {
    public var steps: Int?
    public var stepGoal: Int
    public var waterMillilitres: Int
    public var waterGoal: Int
    public var streak: Int
    public var updatedAt: Date

    public init(steps: Int?, stepGoal: Int, waterMillilitres: Int, waterGoal: Int, streak: Int, updatedAt: Date) {
        self.steps = steps
        self.stepGoal = stepGoal
        self.waterMillilitres = waterMillilitres
        self.waterGoal = waterGoal
        self.streak = streak
        self.updatedAt = updatedAt
    }

    public static let empty = PulseWidgetState(steps: nil, stepGoal: 8_000, waterMillilitres: 0, waterGoal: 2_000, streak: 0, updatedAt: .distantPast)

    /// Step progress, 0...1.
    public var stepFraction: Double {
        guard let steps, stepGoal > 0 else { return 0 }
        return min(Double(steps) / Double(stepGoal), 1)
    }

    /// True when the numbers are from today.
    public func isFromToday(calendar: Calendar = .current) -> Bool {
        calendar.isDateInToday(updatedAt)
    }

    private static let key = "pulse.widget.state.v1"

    public static func load() -> PulseWidgetState {
        guard let data = PulseShared.defaults?.data(forKey: key),
              let state = try? JSONDecoder().decode(PulseWidgetState.self, from: data) else { return .empty }
        return state
    }

    public func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        PulseShared.defaults?.set(data, forKey: Self.key)
    }
}

/// Text, links and images shared into Pulse from other apps through the
/// share extension. The app shows them under Tools > Shared with Pulse.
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
    private static let key = "pulse.inbox.v1"
    private static let limit = 50

    public static func load() -> [SharedInboxItem] {
        guard let data = PulseShared.defaults?.data(forKey: key),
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
        PulseShared.defaults?.set(data, forKey: key)
    }
}
