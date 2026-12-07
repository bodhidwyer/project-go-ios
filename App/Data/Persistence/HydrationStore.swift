import Foundation
import Observation
import SwiftData
import ProjectGoKit

/// Bridges the pure `HydrationLedger` to SwiftData and Apple Health.
///
/// Order of operations for every change: update the ledger (validation),
/// persist locally (source of truth, works offline), then mirror to Health
/// in the background. A failed Health write leaves `isSyncedToHealth` false
/// and is retried by `syncPendingToHealth()`; it never blocks logging.
@MainActor
@Observable
final class HydrationStore {
    private(set) var ledger = HydrationLedger()
    private(set) var lastError: String?

    /// The caller must keep the owning ModelContainer alive for the store's
    /// lifetime; the app does this by holding it in `ProjectGoApp`.
    private let context: ModelContext
    private let health: HealthDataProviding
    private let calendar: Calendar

    init(context: ModelContext, health: HealthDataProviding, calendar: Calendar = .current) {
        self.context = context
        self.health = health
        self.calendar = calendar
        reload()
    }

    var canUndo: Bool { ledger.canUndo }

    func total(on day: DayKey) -> Double { ledger.total(on: day, calendar: calendar) }
    func entries(on day: DayKey) -> [HydrationEntry] { ledger.entries(on: day, calendar: calendar) }
    func dailyTotals(in range: ClosedRange<DayKey>) -> [DayKey: Double] { ledger.dailyTotals(in: range, calendar: calendar) }

    // MARK: User actions

    func log(millilitres: Double, at date: Date = .now) {
        perform { try $0.add(HydrationEntry(date: date, millilitres: millilitres)) }
    }

    func edit(_ id: UUID, millilitres: Double? = nil, date: Date? = nil) {
        perform { try $0.update(id: id, millilitres: millilitres, date: date) }
    }

    func delete(_ id: UUID) {
        perform { try $0.remove(id: id) }
    }

    func undo() {
        guard let change = ledger.undo() else { return }
        persist(change)
    }

    // MARK: Health sync

    /// Imports water other apps wrote to Health for the last `days` days.
    func importFromHealth(days: Int = 30) async {
        let today = DayKey(.now, calendar: calendar)
        let start = today.adding(days: -days, calendar: calendar).startDate(in: calendar)
        let interval = DateInterval(start: start, end: today.interval(in: calendar).end)
        guard let external = try? await health.externalWater(in: interval) else { return }
        for entry in ledger.merge(healthEntries: external) {
            context.insert(WaterRecord(entry, isSyncedToHealth: true))
        }
        save()
    }

    func syncPendingToHealth() async {
        let descriptor = FetchDescriptor<WaterRecord>(predicate: #Predicate { !$0.isSyncedToHealth })
        guard let pending = try? context.fetch(descriptor) else { return }
        for record in pending where record.sourceRaw == HydrationEntry.Source.app.rawValue {
            await mirror(record.entry)
        }
    }

    // MARK: Private

    private func perform(_ mutation: (inout HydrationLedger) throws -> HydrationLedger.Change) {
        do {
            let change = try mutation(&ledger)
            lastError = nil
            persist(change)
        } catch HydrationLedger.LedgerError.invalidAmount {
            lastError = "That amount doesn't look right. Entries can be 10 ml to 2 litres."
        } catch {
            lastError = "Couldn't update your water log."
        }
    }

    private func persist(_ change: HydrationLedger.Change) {
        switch change {
        case .added(let entry):
            context.insert(WaterRecord(entry))
            save()
            Task { await mirror(entry) }
        case .updated(_, let new):
            if let record = record(id: new.id) {
                record.apply(new)
                record.isSyncedToHealth = false
            }
            save()
            Task { await mirror(new) }
        case .removed(let entry):
            if let record = record(id: entry.id) { context.delete(record) }
            save()
            guard entry.source == .app else { return }
            Task { try? await health.deleteWater(entryID: entry.id) }
        }
    }

    private func mirror(_ entry: HydrationEntry) async {
        guard entry.source == .app else { return }
        do {
            let sampleID = try await health.saveWater(entry)
            ledger.attach(healthSampleID: sampleID, to: entry.id)
            if let record = record(id: entry.id) {
                record.healthSampleID = sampleID
                record.isSyncedToHealth = true
                save()
            }
        } catch {
            // Left unsynced; retried on next launch. Logging still worked.
        }
    }

    private func record(id: UUID) -> WaterRecord? {
        var descriptor = FetchDescriptor<WaterRecord>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func reload() {
        let records = (try? context.fetch(FetchDescriptor<WaterRecord>())) ?? []
        ledger = HydrationLedger(entries: records.map(\.entry))
    }

    private func save() {
        do { try context.save() } catch { lastError = "Couldn't save your water log." }
    }
}
