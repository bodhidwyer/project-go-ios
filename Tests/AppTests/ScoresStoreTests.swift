import XCTest
import ProjectGoKit
@testable import ProjectGo

/// Runs the whole score pipeline over the Debug sample data, which is
/// deterministic: the same day always gets the same numbers.
@MainActor
final class ScoresStoreTests: XCTestCase {
    private func loadedStore() async -> ScoresStore {
        let store = ScoresStore(health: FixtureHealth())
        await store.refresh(sleepNeed: 8 * 3_600, birthYear: nil)
        return store
    }

    func testTrendsReachPastTheDetailWindowButStrainDoesNot() async {
        let store = await loadedStore()
        let firstDetailDay = store.today.adding(days: -(store.historyDays - 1))
        XCTAssertTrue(store.hasLoaded)
        XCTAssertTrue(store.series(.sleep).keys.contains { $0 < firstDetailDay },
                      "Sleep scores should go back further than two weeks for Trends")
        XCTAssertTrue(store.series(.recovery).keys.contains { $0 < firstDetailDay })
        let strainDays = store.series(.strain).keys
        XCTAssertFalse(strainDays.isEmpty)
        XCTAssertTrue(strainDays.allSatisfy { $0 >= firstDetailDay },
                      "Strain needs minute heart rate, which only loads for the last two weeks")
    }

    func testYesterdayHasAllThreeScores() async {
        let store = await loadedStore()
        let yesterday = store.days[store.today.adding(days: -1)]
        XCTAssertNotNil(yesterday?.sleep)
        XCTAssertNotNil(yesterday?.recovery)
        XCTAssertNotNil(yesterday?.strain)
    }

    func testWorkoutsAreFoundInTheLastWeek() async {
        let store = await loadedStore()
        let sessions = (1...7).flatMap { store.days[store.today.adding(days: -$0)]?.sessions ?? [] }
        XCTAssertFalse(sessions.isEmpty, "Every sample day has at least one stretch of exercise")
        XCTAssertTrue(sessions.allSatisfy { $0.end > $0.start })
    }

    func testUsualRangeSurroundsTheBaseline() async throws {
        let store = await loadedStore()
        let range = try XCTUnwrap(store.hrvUsualRange)
        let usual = try XCTUnwrap(store.usual(.variability, before: store.today))
        XCTAssertLessThan(range.lowerBound, range.upperBound)
        XCTAssertTrue(range.contains(usual))
        let resting = try XCTUnwrap(store.restingUsualRange)
        XCTAssertTrue(resting.contains(try XCTUnwrap(store.usual(.resting, before: store.today))))
    }

    func testHistoryKeysAreTwoWeeksEndingToday() {
        let store = ScoresStore(health: FixtureHealth())
        XCTAssertEqual(store.historyKeys.count, store.historyDays)
        XCTAssertEqual(store.historyKeys.last, store.today)
        XCTAssertEqual(store.historyKeys, store.historyKeys.sorted())
    }
}
