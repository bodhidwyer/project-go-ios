import XCTest
@testable import ProjectGoKit

final class ChallengeTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_797_000_000)

    private func sample() -> Challenge {
        Challenge(name: "Office week", startDay: day(2026, 12, 7), days: 7, dailyTarget: 8_000)
    }

    func testInviteRoundTrips() throws {
        let challenge = sample()
        let url = try XCTUnwrap(ChallengeLink.inviteURL(for: challenge, scheme: "stride"))
        XCTAssertEqual(url.scheme, "stride")
        XCTAssertEqual(url.host, "challenge")
        guard case .invite(let read) = ChallengeLink.parse(url, now: now) else { return XCTFail("Not an invite") }
        XCTAssertEqual(read.id, challenge.id)
        XCTAssertEqual(read.name, "Office week")
        XCTAssertEqual(read.startDay, day(2026, 12, 7))
        XCTAssertEqual(read.days, 7)
        XCTAssertEqual(read.dailyTarget, 8_000)
        XCTAssertTrue(read.members.isEmpty)
    }

    func testProgressRoundTrips() throws {
        let member = ChallengeMember(id: UUID(), name: "Sam", total: 42_000, daysMet: 4, updatedAt: now)
        let id = UUID()
        let url = try XCTUnwrap(ChallengeLink.progressURL(challengeID: id, member: member, scheme: "stride"))
        XCTAssertEqual(ChallengeLink.parse(url, now: now), .progress(challengeID: id, member: member))
    }

    func testRejectsOutOfRangeInvites() throws {
        var tooLong = sample()
        tooLong.days = 90
        let url = try XCTUnwrap(ChallengeLink.inviteURL(for: tooLong, scheme: "stride"))
        XCTAssertNil(ChallengeLink.parse(url, now: now))

        var tiny = sample()
        tiny.dailyTarget = 10
        XCTAssertNil(ChallengeLink.parse(try XCTUnwrap(ChallengeLink.inviteURL(for: tiny, scheme: "stride")), now: now))
    }

    func testRejectsJunkAndOversizedPayloads() {
        XCTAssertNil(ChallengeLink.parse(URL(string: "stride://challenge?d=not-json")!, now: now))
        XCTAssertNil(ChallengeLink.parse(URL(string: "stride://today")!, now: now))
        let huge = String(repeating: "A", count: ChallengeLink.payloadLimit + 1)
        XCTAssertNil(ChallengeLink.parse(URL(string: "stride://challenge?d=\(huge)")!, now: now))
    }

    func testRejectsProgressFromTheFuture() throws {
        let member = ChallengeMember(id: UUID(), name: "Sam", total: 1_000, daysMet: 0, updatedAt: now.addingTimeInterval(7 * 86_400))
        let url = try XCTUnwrap(ChallengeLink.progressURL(challengeID: UUID(), member: member, scheme: "stride"))
        XCTAssertNil(ChallengeLink.parse(url, now: now))
    }

    func testCleanStripsControlCharactersAndCuts() {
        XCTAssertEqual(ChallengeLink.clean("  Sam\u{0007}\u{202E}my  ", limit: 24), "Sammy")
        XCTAssertEqual(ChallengeLink.clean(String(repeating: "x", count: 60), limit: 24).count, 24)
        XCTAssertEqual(ChallengeLink.clean(" \n ", limit: 24), "")
    }

    func testFindsTheLinkInsidePastedText() throws {
        let url = try XCTUnwrap(ChallengeLink.inviteURL(for: sample(), scheme: "stride"))
        let message = "Join my challenge! \(url.absoluteString) see you there"
        guard case .invite = ChallengeLink.parse(text: message, scheme: "stride", now: now) else { return XCTFail("No invite found") }
    }

    func testRejectsImpossibleDates() throws {
        // 31 February would roll into March if it were accepted.
        var challenge = sample()
        challenge.startDay = DayKey(year: 2026, month: 2, day: 31)
        let url = try XCTUnwrap(ChallengeLink.inviteURL(for: challenge, scheme: "stride"))
        XCTAssertNil(ChallengeLink.parse(url, now: now))
    }

    func testNewerProgressWinsAndOlderIsIgnored() {
        var challenge = sample()
        let id = UUID()
        challenge.record(ChallengeMember(id: id, name: "Sam", total: 10_000, daysMet: 1, updatedAt: now))
        challenge.record(ChallengeMember(id: id, name: "Sam", total: 5_000, daysMet: 0, updatedAt: now.addingTimeInterval(-60)))
        XCTAssertEqual(challenge.members.count, 1)
        XCTAssertEqual(challenge.members.first?.total, 10_000)
        challenge.record(ChallengeMember(id: id, name: "Sam", total: 20_000, daysMet: 2, updatedAt: now.addingTimeInterval(60)))
        XCTAssertEqual(challenge.members.first?.total, 20_000)
    }

    func testOwnProgressCountsOnlyStartedDays() {
        let challenge = sample()
        let steps: [DayKey: Double] = [
            day(2026, 12, 6): 30_000, // before the start
            day(2026, 12, 7): 9_000,
            day(2026, 12, 8): 4_000,
            day(2026, 12, 9): 12_000,
        ]
        let progress = challenge.progress(steps: steps, today: day(2026, 12, 9))
        XCTAssertEqual(progress.total, 25_000)
        XCTAssertEqual(progress.daysMet, 2)
        XCTAssertEqual(challenge.elapsedDays(today: day(2026, 12, 1)), [])
        XCTAssertEqual(challenge.elapsedDays(today: day(2026, 12, 31)).count, 7)
    }
}
