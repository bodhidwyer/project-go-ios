import Foundation

/// The in-memory model of the user's water log, with undo.
///
/// Every mutation is a reversible `Change`, so undo restores the exact prior
/// state. An undo can never double-delete or resurrect an edited value.
/// Persistence (SwiftData) and HealthKit mirroring observe the changes this
/// type emits; they don't reimplement the rules.
public struct HydrationLedger: Equatable, Sendable {
    public enum Change: Equatable, Sendable {
        case added(HydrationEntry)
        case updated(old: HydrationEntry, new: HydrationEntry)
        case removed(HydrationEntry)

        var inverse: Change {
            switch self {
            case .added(let entry): .removed(entry)
            case .removed(let entry): .added(entry)
            case .updated(let old, let new): .updated(old: new, new: old)
            }
        }
    }

    public enum LedgerError: Error, Equatable {
        case invalidAmount
        case entryNotFound
        case duplicateEntry
    }

    public private(set) var entries: [UUID: HydrationEntry]
    private var undoStack: [Change] = []
    public static let undoDepth = 20

    public init(entries: [HydrationEntry] = []) {
        self.entries = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    public var canUndo: Bool { !undoStack.isEmpty }

    // MARK: Mutations

    @discardableResult
    public mutating func add(_ entry: HydrationEntry) throws -> Change {
        guard HydrationLimits.isValid(entry.millilitres) else { throw LedgerError.invalidAmount }
        guard entries[entry.id] == nil else { throw LedgerError.duplicateEntry }
        return record(apply(.added(entry)))
    }

    @discardableResult
    public mutating func update(id: UUID, millilitres: Double? = nil, date: Date? = nil) throws -> Change {
        guard let old = entries[id] else { throw LedgerError.entryNotFound }
        var new = old
        if let millilitres {
            guard HydrationLimits.isValid(millilitres) else { throw LedgerError.invalidAmount }
            new.millilitres = millilitres
        }
        if let date { new.date = date }
        return record(apply(.updated(old: old, new: new)))
    }

    @discardableResult
    public mutating func remove(id: UUID) throws -> Change {
        guard let entry = entries[id] else { throw LedgerError.entryNotFound }
        return record(apply(.removed(entry)))
    }

    /// Reverts the most recent change and returns the change that was applied
    /// to do so (callers mirror it to storage), or nil if there's nothing to undo.
    @discardableResult
    public mutating func undo() -> Change? {
        guard let last = undoStack.popLast() else { return nil }
        return apply(last.inverse)
    }

    /// Merges entries imported from Apple Health. Samples already present
    /// (matched by HealthKit UUID) are skipped, so repeated imports are
    /// idempotent. Imports are not undoable; they aren't user actions.
    @discardableResult
    public mutating func merge(healthEntries: [HydrationEntry]) -> [HydrationEntry] {
        let known = Set(entries.values.compactMap(\.healthSampleID))
        var inserted: [HydrationEntry] = []
        for entry in healthEntries {
            guard let sampleID = entry.healthSampleID, !known.contains(sampleID), entries[entry.id] == nil else { continue }
            entries[entry.id] = entry
            inserted.append(entry)
        }
        return inserted
    }

    /// Links an app-created entry to the HealthKit sample written for it.
    public mutating func attach(healthSampleID: UUID, to id: UUID) {
        entries[id]?.healthSampleID = healthSampleID
    }

    // MARK: Queries

    public func entries(on day: DayKey, calendar: Calendar = .current) -> [HydrationEntry] {
        let interval = day.interval(in: calendar)
        return entries.values
            .filter { interval.contains($0.date) && $0.date < interval.end }
            .sorted { $0.date > $1.date }
    }

    public func total(on day: DayKey, calendar: Calendar = .current) -> Double {
        entries(on: day, calendar: calendar).reduce(0) { $0 + $1.millilitres }
    }

    /// Daily totals for each day in `range`. Days with no entries are 0, which
    /// for water genuinely means "drank nothing logged".
    public func dailyTotals(in range: ClosedRange<DayKey>, calendar: Calendar = .current) -> [DayKey: Double] {
        var totals = Dictionary(uniqueKeysWithValues: range.days(calendar: calendar).map { ($0, 0.0) })
        for entry in entries.values {
            let day = DayKey(entry.date, calendar: calendar)
            if range.contains(day) { totals[day, default: 0] += entry.millilitres }
        }
        return totals
    }

    // MARK: Private

    private mutating func apply(_ change: Change) -> Change {
        switch change {
        case .added(let entry): entries[entry.id] = entry
        case .removed(let entry): entries[entry.id] = nil
        case .updated(_, let new): entries[new.id] = new
        }
        return change
    }

    private mutating func record(_ change: Change) -> Change {
        undoStack.append(change)
        if undoStack.count > Self.undoDepth { undoStack.removeFirst(undoStack.count - Self.undoDepth) }
        return change
    }
}
