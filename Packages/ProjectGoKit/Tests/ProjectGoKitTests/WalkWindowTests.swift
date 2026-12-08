import XCTest
@testable import ProjectGoKit

final class WalkWindowTests: XCTestCase {
    let calendar = londonCalendar()

    func testNoSuggestionsOnceGoalIsMet() {
        let request = WalkWindowRequest(now: date(2026, 6, 1, 10), remainingSteps: 0)
        XCTAssertTrue(WalkWindowRecommender.recommend(request, calendar: calendar).isEmpty)
    }

    func testWorksWithoutAnyWeatherOrSunData() {
        let request = WalkWindowRequest(now: date(2026, 6, 1, 10, 7), remainingSteps: 3_000)
        let windows = WalkWindowRecommender.recommend(request, calendar: calendar)
        XCTAssertFalse(windows.isEmpty)
        XCTAssertTrue(windows.allSatisfy { $0.reason == .fitsGoal })
        XCTAssertTrue(windows.allSatisfy { $0.start > request.now })
        XCTAssertEqual(windows.first?.minutes, 29) // 3,000 / 105 rounded up
    }

    func testPrefersGoldenHour() {
        let sunset = date(2026, 6, 1, 21, 15)
        let request = WalkWindowRequest(now: date(2026, 6, 1, 14), remainingSteps: 2_000, preferredHours: 7...22, sunset: sunset)
        let windows = WalkWindowRecommender.recommend(request, calendar: calendar)
        XCTAssertTrue(windows.contains { $0.reason == .goldenHour })
    }

    func testAvoidsRainAndSuggestsBeforeIt() {
        let now = date(2026, 6, 1, 12)
        let forecast = (12...21).map { hour in
            HourForecast(start: date(2026, 6, 1, hour), temperatureCelsius: 18, precipitationChance: hour >= 15 ? 0.8 : 0.05)
        }
        let request = WalkWindowRequest(now: now, remainingSteps: 2_000, forecast: forecast)
        let windows = WalkWindowRecommender.recommend(request, calendar: calendar)
        XCTAssertTrue(windows.allSatisfy { calendar.component(.hour, from: $0.start) < 15 })
        XCTAssertTrue(windows.contains { $0.reason == .beforeRain })
    }

    func testRespectsPreferredHours() {
        let request = WalkWindowRequest(now: date(2026, 6, 1, 20, 50), remainingSteps: 6_000, preferredHours: 7...21)
        XCTAssertTrue(WalkWindowRecommender.recommend(request, calendar: calendar).isEmpty)
    }

    func testOneWalkCoversASmallRemainder() {
        let request = WalkWindowRequest(now: date(2026, 6, 1, 10, 7), remainingSteps: 3_000)
        let first = WalkWindowRecommender.recommend(request, calendar: calendar).first
        XCTAssertEqual(first?.steps, 3_045) // 29 minutes at 105 steps a minute
        XCTAssertEqual(first?.coversRemaining, true)
    }

    func testLongRemainderSaysOneWalkIsNotEnough() {
        // 9,000 steps would take 86 minutes; a single walk stops at an hour.
        let request = WalkWindowRequest(now: date(2026, 6, 1, 10, 7), remainingSteps: 9_000)
        let first = WalkWindowRecommender.recommend(request, calendar: calendar).first
        XCTAssertEqual(first?.minutes, 60)
        XCTAssertEqual(first?.steps, 6_300)
        XCTAssertEqual(first?.coversRemaining, false)
    }

    func testStepsFollowThePace() {
        let request = WalkWindowRequest(now: date(2026, 6, 1, 10, 7), remainingSteps: 1_800, pace: .brisk)
        let first = WalkWindowRecommender.recommend(request, calendar: calendar).first
        XCTAssertEqual(first?.minutes, 15)
        XCTAssertEqual(first?.steps, 1_800)
        XCTAssertEqual(first?.coversRemaining, true)
    }

    func testSuggestionsAreSpreadOut() {
        let request = WalkWindowRequest(now: date(2026, 6, 1, 8), remainingSteps: 1_000)
        let windows = WalkWindowRecommender.recommend(request, calendar: calendar)
        for (a, b) in zip(windows, windows.dropFirst()) {
            XCTAssertGreaterThanOrEqual(b.start.timeIntervalSince(a.start), 90 * 60)
        }
    }
}
