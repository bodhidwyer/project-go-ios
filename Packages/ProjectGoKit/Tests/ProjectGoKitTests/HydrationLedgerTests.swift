import XCTest
@testable import ProjectGoKit

final class HydrationLedgerTests: XCTestCase {
    let calendar = londonCalendar()
    let today = day(2026, 12, 7)

    func testAddingAndTotals() throws {
        var ledger = HydrationLedger()
        try ledger.add(HydrationEntry(date: date(2026, 12, 7, 9), millilitres: 250))
        try ledger.add(HydrationEntry(date: date(2026, 12, 7, 23, 59), millilitres: 500))
        try ledger.add(HydrationEntry(date: date(2026, 12, 8, 0, 0), millilitres: 300))
        XCTAssertEqual(ledger.total(on: today, calendar: calendar), 750)
        XCTAssertEqual(ledger.total(on: day(2026, 12, 8), calendar: calendar), 300)
    }

    func testRejectsAbsurdAmounts() {
        var ledger = HydrationLedger()
        XCTAssertThrowsError(try ledger.add(HydrationEntry(date: .now, millilitres: 0)))
        XCTAssertThrowsError(try ledger.add(HydrationEntry(date: .now, millilitres: 50_000)))
        XCTAssertThrowsError(try ledger.add(HydrationEntry(date: .now, millilitres: .nan)))
        XCTAssertTrue(ledger.entries.isEmpty)
    }

    func testEditAndUndoRestoresTheOriginalValue() throws {
        var ledger = HydrationLedger()
        let entry = HydrationEntry(date: date(2026, 12, 7, 10), millilitres: 250)
        try ledger.add(entry)
        try ledger.update(id: entry.id, millilitres: 400)
        XCTAssertEqual(ledger.total(on: today, calendar: calendar), 400)
        var edited = entry
        edited.millilitres = 400
        XCTAssertEqual(ledger.undo(), .updated(old: edited, new: entry))
        XCTAssertEqual(ledger.total(on: today, calendar: calendar), 250)
    }

    func testDeleteAndUndoBringsTheEntryBack() throws {
        var ledger = HydrationLedger()
        let entry = HydrationEntry(date: date(2026, 12, 7, 10), millilitres: 250)
        try ledger.add(entry)
        try ledger.remove(id: entry.id)
        XCTAssertEqual(ledger.total(on: today, calendar: calendar), 0)
        ledger.undo()
        XCTAssertEqual(ledger.entries[entry.id], entry)
    }

    func testUndoingAnAddRemovesItAndCannotGoNegative() throws {
        var ledger = HydrationLedger()
        try ledger.add(HydrationEntry(date: date(2026, 12, 7, 10), millilitres: 250))
        ledger.undo()
        XCTAssertNil(ledger.undo())
        XCTAssertEqual(ledger.total(on: today, calendar: calendar), 0)
        XCTAssertFalse(ledger.canUndo)
    }

    func testEditingAMissingEntryFails() {
        var ledger = HydrationLedger()
        XCTAssertThrowsError(try ledger.update(id: UUID(), millilitres: 100)) { error in
            XCTAssertEqual(error as? HydrationLedger.LedgerError, .entryNotFound)
        }
    }

    func testHealthImportIsIdempotent() {
        var ledger = HydrationLedger()
        let sample = UUID()
        let imported = HydrationEntry(date: date(2026, 12, 7, 8), millilitres: 330, source: .health, healthSampleID: sample)
        XCTAssertEqual(ledger.merge(healthEntries: [imported]).count, 1)
        let reimport = HydrationEntry(date: date(2026, 12, 7, 8), millilitres: 330, source: .health, healthSampleID: sample)
        XCTAssertEqual(ledger.merge(healthEntries: [reimport]).count, 0)
        XCTAssertEqual(ledger.total(on: today, calendar: calendar), 330)
    }

    func testOwnWritesAreNotReimported() throws {
        var ledger = HydrationLedger()
        let entry = HydrationEntry(date: date(2026, 12, 7, 9), millilitres: 250)
        try ledger.add(entry)
        let sample = UUID()
        ledger.attach(healthSampleID: sample, to: entry.id)
        let echo = HydrationEntry(date: entry.date, millilitres: 250, source: .health, healthSampleID: sample)
        XCTAssertTrue(ledger.merge(healthEntries: [echo]).isEmpty)
        XCTAssertEqual(ledger.total(on: today, calendar: calendar), 250)
    }

    func testDailyTotalsIncludeEmptyDays() throws {
        var ledger = HydrationLedger()
        try ledger.add(HydrationEntry(date: date(2026, 12, 5, 9), millilitres: 500))
        let totals = ledger.dailyTotals(in: day(2026, 12, 4)...day(2026, 12, 6), calendar: calendar)
        XCTAssertEqual(totals, [day(2026, 12, 4): 0, day(2026, 12, 5): 500, day(2026, 12, 6): 0])
    }
}
