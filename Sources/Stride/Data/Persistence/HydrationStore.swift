import Foundation
import Observation
import ProjectGoKit

/// Bridges the pure `HydrationLedger` to the saved water log and Apple Health.
///
/// Order of operations for every change: update the ledger (validation),
/// save locally (source of truth, works offline), then mirror to Health in
/// the background. A failed Health write leaves `isSyncedToHealth` false and
/// is retried by `syncPendingToHealth()`; it never blocks logging.
@MainActor
@Observable
final class HydrationStore {
    private(set) var ledger = HydrationLedger()
    private(set) var lastError: String?

    /// Saved rows, one per drink, with their Health sync state. Screens read
    /// the ledger; this is what goes to disk.
    @ObservationIgnored private(set) var records: [WaterRecord] = []
    @ObservationIgnored private var file: RecordFile<WaterRecord>
    private let health: HealthDataProviding
    private let calendar: Calendar

    init(file: RecordFile<WaterRecord>, health: HealthDataProviding, calendar: Calendar = .current) {
        self.file = file
        self.health = health
        self.calendar = calendar
        reload()
    }

    var canUndo: Bool { ledger.canUndo }
    var backupRecords: [WaterRecord] { records }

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

    func restore(_ backup: [WaterRecord]) {
        records = backup
        ledger = HydrationLedger(entries: backup.map(\.entry))
        lastError = nil
        save()
    }

    // MARK: Health sync

    /// Imports water other apps wrote to Health for the last `days` days.
    func importFromHealth(days: Int = 30) async {
        let today = DayKey(.now, calendar: calendar)
        let start = today.adding(days: -days, calendar: calendar).startDate(in: calendar)
        let interval = DateInterval(start: start, end: today.interval(in: calendar).end)
        guard let external = try? await health.externalWater(in: interval) else { return }
        let imported = ledger.merge(healthEntries: external)
        guard !imported.isEmpty else { return }
        records += imported.map { WaterRecord($0, isSyncedToHealth: true) }
        save()
    }

    func syncPendingToHealth() async {
        let pending = records.filter { !$0.isSyncedToHealth && $0.sourceRaw == HydrationEntry.Source.app.rawValue }
        for record in pending {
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
            records.append(WaterRecord(entry))
            save()
            Task { await mirror(entry) }
        case .updated(_, let new):
            if let index = index(of: new.id) {
                records[index].apply(new)
                records[index].isSyncedToHealth = false
            }
            save()
            Task { await mirror(new) }
        case .removed(let entry):
            records.removeAll { $0.id == entry.id }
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
            // Looked up again after the await: the drink may have been edited
            // or deleted while Health was saving.
            if let index = index(of: entry.id) {
                records[index].healthSampleID = sampleID
                records[index].isSyncedToHealth = true
                save()
            }
        } catch {
            // Left unsynced; retried on next launch. Logging still worked.
        }
    }

    private func index(of id: UUID) -> Int? {
        records.firstIndex { $0.id == id }
    }

    private func reload() {
        do {
            records = try file.load()
        } catch {
            // The file is there but can't be read right now. Leave it alone
            // and work in memory, so nothing on disk gets overwritten.
            records = []
            file = .inMemory
            lastError = "Couldn't open your saved water log, so new drinks won't be kept this time."
        }
        ledger = HydrationLedger(entries: records.map(\.entry))
    }

    private func save() {
        do { try file.save(records) } catch { lastError = "Couldn't save your water log." }
    }
}
