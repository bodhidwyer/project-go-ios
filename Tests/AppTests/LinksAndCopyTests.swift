import XCTest
import ProjectGoKit
@testable import ProjectGo

@MainActor
final class LinksAndCopyTests: XCTestCase {
    func testScoreLinksOpenTheirDetailOnToday() {
        let router = TabRouter()
        router.tab = .you
        router.open(.recovery)
        XCTAssertEqual(router.tab, .today)
        XCTAssertEqual(router.todayPath, [.score(.recovery)])
        router.open(.sleep)
        XCTAssertEqual(router.todayPath, [.score(.sleep)])
    }

    func testCoachLinkSwitchesTab() {
        let router = TabRouter()
        router.open(.coach)
        XCTAssertEqual(router.tab, .coach)
    }

    func testEveryLinkSurvivesARoundTripThroughItsURL() {
        let links: [AppConfiguration.DeepLink] = [.today, .water, .plan, .insights, .settings, .sleep, .recovery, .strain, .coach]
        for link in links {
            XCTAssertEqual(link.url.host().flatMap(AppConfiguration.DeepLink.init(rawValue:)), link)
        }
    }

    func testDurationDropsZeroMinutes() {
        XCTAssertEqual(ScoreCopy.duration(8 * 3_600), "8h")
        XCTAssertEqual(ScoreCopy.duration(7 * 3_600 + 12 * 60), "7h 12m")
        XCTAssertEqual(ScoreCopy.duration(45 * 60), "45m")
    }
}
