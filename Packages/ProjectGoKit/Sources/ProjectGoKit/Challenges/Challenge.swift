import Foundation

/// A private step challenge between friends. There is no server: the
/// challenge travels as an invite link, and each person sends their own
/// progress as a link when they choose to. Nobody's numbers move unless
/// they share them.
public struct Challenge: Codable, Equatable, Identifiable, Sendable {
    public static let nameLimit = 40
    public static let dayRange = 3...31
    public static let targetRange = 1_000...50_000

    public let id: UUID
    public var name: String
    public var startDay: DayKey
    public var days: Int
    /// Steps a day that count as a day met.
    public var dailyTarget: Int
    /// Friends whose progress links were opened on this iPhone.
    public var members: [ChallengeMember]

    public init(id: UUID = UUID(), name: String, startDay: DayKey, days: Int, dailyTarget: Int, members: [ChallengeMember] = []) {
        self.id = id
        self.name = name
        self.startDay = startDay
        self.days = days
        self.dailyTarget = dailyTarget
        self.members = members
    }

    public var endDay: DayKey { startDay.adding(days: days - 1) }

    public func contains(_ day: DayKey) -> Bool { day >= startDay && day <= endDay }

    /// The challenge's days that have started by `today`.
    public func elapsedDays(today: DayKey) -> [DayKey] {
        guard today >= startDay else { return [] }
        let last = min(today, endDay)
        return (0...startDay.days(until: last)).map { startDay.adding(days: $0) }
    }

    /// Adds a friend's progress, or updates it if they're already in.
    /// An older link never overwrites a newer one.
    public mutating func record(_ member: ChallengeMember) {
        if let index = members.firstIndex(where: { $0.id == member.id }) {
            guard member.updatedAt >= members[index].updatedAt else { return }
            members[index] = member
        } else {
            members.append(member)
        }
    }

    /// Totals and days met for the person on this iPhone, from their own
    /// daily steps. Days without data count as zero steps.
    public func progress(steps: [DayKey: Double], today: DayKey) -> (total: Int, daysMet: Int) {
        let days = elapsedDays(today: today)
        let values = days.map { Int((steps[$0] ?? 0).rounded()) }
        return (values.reduce(0, +), values.filter { $0 >= dailyTarget }.count)
    }
}

public struct ChallengeMember: Codable, Equatable, Identifiable, Sendable {
    public static let nameLimit = 24

    public let id: UUID
    public var name: String
    public var total: Int
    public var daysMet: Int
    public var updatedAt: Date

    public init(id: UUID, name: String, total: Int, daysMet: Int, updatedAt: Date) {
        self.id = id
        self.name = name
        self.total = total
        self.daysMet = daysMet
        self.updatedAt = updatedAt
    }
}

/// Invite and progress links. A link carries a small JSON payload, base64url
/// encoded, in the `d` query item. Everything read from a link is checked
/// and trimmed: links come from other people and can be edited by anyone.
public enum ChallengeLink: Equatable, Sendable {
    case invite(Challenge)
    case progress(challengeID: UUID, member: ChallengeMember)

    /// Longest payload accepted, in characters.
    public static let payloadLimit = 1_024

    private struct InvitePayload: Codable {
        var v: Int
        var id: UUID
        var n: String
        var s: String
        var d: Int
        var t: Int
    }

    private struct ProgressPayload: Codable {
        var v: Int
        var c: UUID
        var m: UUID
        var n: String
        var t: Int
        var k: Int
        var u: Double
    }

    // MARK: Making links

    public static func inviteURL(for challenge: Challenge, scheme: String) -> URL? {
        let payload = InvitePayload(v: 1, id: challenge.id, n: challenge.name, s: challenge.startDay.description, d: challenge.days, t: challenge.dailyTarget)
        return url(scheme: scheme, host: "challenge", payload: payload)
    }

    public static func progressURL(challengeID: UUID, member: ChallengeMember, scheme: String) -> URL? {
        let payload = ProgressPayload(v: 1, c: challengeID, m: member.id, n: member.name, t: member.total, k: member.daysMet, u: member.updatedAt.timeIntervalSince1970.rounded())
        return url(scheme: scheme, host: "progress", payload: payload)
    }

    private static func url<P: Encodable>(scheme: String, host: String, payload: P) -> URL? {
        guard let data = try? JSONEncoder().encode(payload) else { return nil }
        var parts = URLComponents()
        parts.scheme = scheme
        parts.host = host
        parts.queryItems = [URLQueryItem(name: "d", value: base64URL(data))]
        return parts.url
    }

    // MARK: Reading links

    /// Reads an invite or progress link. Nil for anything else, including a
    /// link whose numbers are out of range.
    public static func parse(_ url: URL, now: Date = .now) -> ChallengeLink? {
        guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = parts.host,
              let encoded = parts.queryItems?.first(where: { $0.name == "d" })?.value,
              encoded.count <= payloadLimit,
              let data = data(fromBase64URL: encoded) else { return nil }
        let decoder = JSONDecoder()
        switch host {
        case "challenge":
            guard let payload = try? decoder.decode(InvitePayload.self, from: data), payload.v == 1,
                  let start = day(from: payload.s),
                  Challenge.dayRange.contains(payload.d),
                  Challenge.targetRange.contains(payload.t) else { return nil }
            let name = clean(payload.n, limit: Challenge.nameLimit)
            guard !name.isEmpty else { return nil }
            return .invite(Challenge(id: payload.id, name: name, startDay: start, days: payload.d, dailyTarget: payload.t))
        case "progress":
            guard let payload = try? decoder.decode(ProgressPayload.self, from: data), payload.v == 1,
                  (0...(Challenge.dayRange.upperBound * 200_000)).contains(payload.t),
                  (0...Challenge.dayRange.upperBound).contains(payload.k),
                  payload.u.isFinite,
                  payload.u <= now.timeIntervalSince1970 + 86_400 else { return nil }
            let name = clean(payload.n, limit: ChallengeMember.nameLimit)
            guard !name.isEmpty else { return nil }
            let member = ChallengeMember(id: payload.m, name: name, total: payload.t, daysMet: payload.k, updatedAt: Date(timeIntervalSince1970: payload.u))
            return .progress(challengeID: payload.c, member: member)
        default:
            return nil
        }
    }

    /// Finds the first link in pasted text, such as a whole message that
    /// was copied with the link inside it.
    public static func parse(text: String, scheme: String, now: Date = .now) -> ChallengeLink? {
        for word in text.split(whereSeparator: { $0.isWhitespace || $0 == "<" || $0 == ">" || $0 == "\"" }) {
            guard word.hasPrefix("\(scheme)://"), let url = URL(string: String(word)) else { continue }
            if let link = parse(url, now: now) { return link }
        }
        return nil
    }

    /// Trims whitespace, drops control and formatting characters and cuts
    /// to `limit` characters.
    public static func clean(_ text: String, limit: Int) -> String {
        let kept = text.unicodeScalars.filter { scalar in
            !CharacterSet.controlCharacters.contains(scalar) && scalar.properties.generalCategory != .format
        }
        let cleaned = String(String.UnicodeScalarView(kept)).trimmingCharacters(in: .whitespacesAndNewlines)
        return String(cleaned.prefix(limit))
    }

    private static func day(from text: String) -> DayKey? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (2000...2100).contains(parts[0]), (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        let key = DayKey(year: parts[0], month: parts[1], day: parts[2])
        // Rejects dates such as 31 February, which would roll over.
        return DayKey(key.startDate()) == key ? key : nil
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func data(fromBase64URL text: String) -> Data? {
        var base64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 { base64 += String(repeating: "=", count: 4 - remainder) }
        return Data(base64Encoded: base64)
    }
}
