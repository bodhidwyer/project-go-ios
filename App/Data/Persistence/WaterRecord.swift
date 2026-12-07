import Foundation
import SwiftData
import ProjectGoKit

/// SwiftData row for one drink. Mirrors `HydrationEntry`; the ledger in
/// ProjectGoKit owns the rules, this type only stores.
@Model
final class WaterRecord {
    @Attribute(.unique) var id: UUID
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

    func apply(_ entry: HydrationEntry) {
        date = entry.date
        millilitres = entry.millilitres
        healthSampleID = entry.healthSampleID
    }
}
