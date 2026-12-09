import Foundation
import ProjectGoKit

/// One saved drink. Mirrors `HydrationEntry`; the ledger in ProjectGoKit owns
/// the rules, and this type stores the entry with its Apple Health sync state.
struct WaterRecord: Codable, Equatable, Identifiable {
    let id: UUID
    var date: Date
    var millilitres: Double
    var sourceRaw: String
    var healthSampleID: UUID?
    /// True once Apple Health holds the current version of this entry.
    var isSyncedToHealth: Bool

    init(_ entry: HydrationEntry, isSyncedToHealth: Bool = false) {
        id = entry.id
        date = entry.date
        millilitres = entry.millilitres
        sourceRaw = entry.source.rawValue
        healthSampleID = entry.healthSampleID
        self.isSyncedToHealth = isSyncedToHealth
    }

    var entry: HydrationEntry {
        HydrationEntry(
            id: id,
            date: date,
            millilitres: millilitres,
            source: HydrationEntry.Source(rawValue: sourceRaw) ?? .app,
            healthSampleID: healthSampleID
        )
    }

    mutating func apply(_ entry: HydrationEntry) {
        date = entry.date
        millilitres = entry.millilitres
        healthSampleID = entry.healthSampleID
    }
}
