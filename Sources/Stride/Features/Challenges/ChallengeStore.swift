import Foundation
import Observation
import ProjectGoKit

/// Private step challenges, saved on this iPhone as one JSON file. Friends
/// join with an invite link and send their progress as links of their own;
/// nothing goes through a server.
@MainActor
@Observable
final class ChallengeStore {
    private(set) var challenges: [Challenge] = []
    /// A one-line note after a link is opened, such as "Joined Office week".
    var notice: String?

    @ObservationIgnored private var file: RecordFile<Challenge>
    @ObservationIgnored private let defaults: UserDefaults

    private static let memberIDKey = "challenges.memberID"
    private static let nameKey = "challenges.displayName"
    static let maximum = 20

    init(file: RecordFile<Challenge> = .named("challenges"), defaults: UserDefaults = .standard) {
        self.file = file
        self.defaults = defaults
        self.displayName = defaults.string(forKey: Self.nameKey) ?? ""
        do {
            challenges = try file.load()
        } catch {
            // Unreadable right now: leave the file alone and work in memory.
            self.file = .inMemory
        }
    }

    /// The ID friends see this person under. Made once, kept on this iPhone.
    var memberID: UUID {
        if let saved = defaults.string(forKey: Self.memberIDKey).flatMap(UUID.init(uuidString:)) { return saved }
        let fresh = UUID()
        defaults.set(fresh.uuidString, forKey: Self.memberIDKey)
        return fresh
    }

    /// The name on this person's progress links. Cleaned when a link is
    /// made, so typing isn't fought while it happens.
    var displayName: String {
        didSet { defaults.set(displayName, forKey: Self.nameKey) }
    }

    func create(name: String, startDay: DayKey, days: Int, dailyTarget: Int) -> Challenge? {
        let cleaned = ChallengeLink.clean(name, limit: Challenge.nameLimit)
        guard !cleaned.isEmpty, challenges.count < Self.maximum,
              Challenge.dayRange.contains(days), Challenge.targetRange.contains(dailyTarget) else { return nil }
        let challenge = Challenge(name: cleaned, startDay: startDay, days: days, dailyTarget: dailyTarget)
        challenges.insert(challenge, at: 0)
        save()
        return challenge
    }

    func delete(_ id: UUID) {
        challenges.removeAll { $0.id == id }
        save()
    }

    /// Handles an opened or pasted link. Returns true when it was a
    /// challenge link at all, so the caller can stop looking.
    @discardableResult
    func open(_ link: ChallengeLink) -> Bool {
        switch link {
        case .invite(let challenge):
            if challenges.contains(where: { $0.id == challenge.id }) {
                notice = "You're already in \(challenge.name)."
            } else if challenges.count >= Self.maximum {
                notice = "You're in \(Self.maximum) challenges already. Leave one to join another."
            } else {
                challenges.insert(challenge, at: 0)
                save()
                notice = "Joined \(challenge.name)."
            }
        case .progress(let challengeID, let member):
            guard member.id != memberID else {
                notice = "That's your own progress link."
                return true
            }
            guard let index = challenges.firstIndex(where: { $0.id == challengeID }) else {
                notice = "Open the invite for that challenge first, then the progress link."
                return true
            }
            challenges[index].record(member)
            save()
            notice = "Updated \(member.name) in \(challenges[index].name)."
        }
        return true
    }

    func progressLink(for challenge: Challenge, steps: [DayKey: Double], today: DayKey) -> URL? {
        let mine = challenge.progress(steps: steps, today: today)
        let cleaned = ChallengeLink.clean(displayName, limit: ChallengeMember.nameLimit)
        let name = cleaned.isEmpty ? "A friend" : cleaned
        let member = ChallengeMember(id: memberID, name: name, total: mine.total, daysMet: mine.daysMet, updatedAt: .now)
        return ChallengeLink.progressURL(challengeID: challenge.id, member: member, scheme: AppConfiguration.urlScheme)
    }

    private func save() {
        try? file.save(challenges)
    }
}
