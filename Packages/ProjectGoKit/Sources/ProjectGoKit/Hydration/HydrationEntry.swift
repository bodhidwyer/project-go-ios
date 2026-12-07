import Foundation

public struct HydrationEntry: Identifiable, Hashable, Codable, Sendable {
    public enum Source: String, Codable, Sendable {
        /// Logged in this app (phone, widget, Watch or Siri).
        case app
        /// Imported from Apple Health, written by another app.
        case health
    }

    public let id: UUID
    public var date: Date
    public var millilitres: Double
    public var source: Source
    /// The HealthKit sample UUID this entry mirrors, if any. Used to make
    /// imports idempotent and to delete the matching sample on removal.
    public var healthSampleID: UUID?

    public init(
        id: UUID = UUID(),
        date: Date,
        millilitres: Double,
        source: Source = .app,
        healthSampleID: UUID? = nil
    ) {
        self.id = id
        self.date = date
        self.millilitres = millilitres
        self.source = source
        self.healthSampleID = healthSampleID
    }
}

public enum HydrationLimits {
    /// One entry can't exceed this. Stops a slipped finger logging 50 litres.
    public static let maximumSingleEntryMillilitres: Double = 2_000
    public static let minimumSingleEntryMillilitres: Double = 10

    public static func isValid(_ millilitres: Double) -> Bool {
        millilitres.isFinite
            && millilitres >= minimumSingleEntryMillilitres
            && millilitres <= maximumSingleEntryMillilitres
    }
}
