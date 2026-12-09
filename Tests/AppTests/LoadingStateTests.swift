import XCTest
import ProjectGoKit
@testable import ProjectGo

/// Screens show a quiet loading state until the first load lands, and only
/// then say a day has no data. These pin down when "loading" ends.
@MainActor
final class LoadingStateTests: XCTestCase {
    func testScoresArePendingOnlyUntilTheFirstLoad() async {
        let store = ScoresStore(health: FixtureHealth())
        XCTAssertTrue(store.isFirstLoadPending(access: .requested))
        XCTAssertFalse(store.isFirstLoadPending(access: .notDetermined),
                       "Without Health connected there's nothing to wait for")
        await store.refresh(sleepNeed: 8 * 3_600, birthYear: nil)
        XCTAssertFalse(store.isFirstLoadPending(access: .requested))
    }

    func testActivityIsPendingOnlyUntilTheFirstLoad() async {
        let store = ActivityStore(health: FakeHealth(), access: .requested)
        XCTAssertTrue(store.isFirstLoadPending)
        await store.refresh()
        XCTAssertFalse(store.isFirstLoadPending,
                       "A day with no steps is an answer, not a load still running")
        XCTAssertEqual(store.todaySteps, 0)
    }

    func testActivityIsNotPendingBeforeHealthIsConnected() {
        let store = ActivityStore(health: FakeHealth(), access: .notDetermined)
        XCTAssertFalse(store.isFirstLoadPending)
    }
}
