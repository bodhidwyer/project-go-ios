import Foundation
import Observation
import StrideShared
#if canImport(Security)
import Security
#endif
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Removes the unused API credential saved by older Stride builds. It was
/// device-only and is never read by the local coach.
private enum LegacyCoachCredentialCleanup {
    private static let migrationKey = "stride.coach.removed-legacy-cloud-key.v1"

    static func run() {
#if canImport(Security)
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: migrationKey) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "dev.projectgo.coach",
            kSecAttrAccount as String: "anthropic-api-key",
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecSuccess || status == errSecItemNotFound {
            defaults.set(true, forKey: migrationKey)
        }
#endif
    }
}

/// The coach uses Apple's on-device model when the device has it ready, and
/// local topic-based guidance everywhere else. Nothing is sent to an API.
/// Conversations stay in memory unless the person opts into its local library.
@MainActor
@Observable
final class CoachStore {
    struct Turn: Identifiable, Equatable, Codable {
        enum Role: String, Equatable, Codable { case user, assistant }
        let id: UUID
        let role: Role
        var text: String
        init(id: UUID = UUID(), role: Role, text: String) {
            self.id = id
            self.role = role
            self.text = text
        }
    }

    private(set) var turns: [Turn] = []
    private(set) var isSending = false
    private(set) var errorMessage: String?
    private(set) var historyEnabled = false
    private static let historyKey = "coach.conversation-library.v1"

#if canImport(FoundationModels)
    private var localSession: LanguageModelSession?
    private var sessionHealthSummary: String?
#endif

    init() {
        LegacyCoachCredentialCleanup.run()
    }

    var engineDescription: String {
#if canImport(FoundationModels)
        if SystemLanguageModel.default.isAvailable {
            return "On-device AI is ready. Your questions and health data stay on this iPhone."
        }
        return "On-device AI isn't ready on this iPhone yet. Quick coaching tips still work."
#else
        return "Quick coaching tips work on this iPhone."
#endif
    }

    func clear() {
        turns = []
        errorMessage = nil
        persistHistory()
#if canImport(FoundationModels)
        localSession = nil
        sessionHealthSummary = nil
#endif
    }

    func setHistoryEnabled(_ enabled: Bool) {
        guard enabled != historyEnabled else { return }
        historyEnabled = enabled
        guard enabled else {
            StrideShared.defaults?.removeObject(forKey: Self.historyKey)
            return
        }
        if turns.isEmpty,
           let data = StrideShared.defaults?.data(forKey: Self.historyKey),
           let saved = try? JSONDecoder().decode([Turn].self, from: data) {
            turns = saved
        }
    }

    private func persistHistory() {
        guard historyEnabled,
              let data = try? JSONEncoder().encode(Array(turns.suffix(80))) else { return }
        StrideShared.defaults?.set(data, forKey: Self.historyKey)
    }

    /// - Parameter healthSummary: today's numbers, only when the person has
    ///   switched on sharing. `nil` means the coach sees none.
    func send(_ text: String, healthSummary: String?) async {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isSending else { return }
        errorMessage = nil
        turns.append(Turn(role: .user, text: question))
        isSending = true
        defer { isSending = false }

        if await streamReply(to: question, healthSummary: healthSummary) {
            persistHistory()
            return
        }
        turns.append(Turn(role: .assistant, text: Self.quickTip(for: question, healthSummary: healthSummary)))
        persistHistory()
    }

    /// True while the coach is thinking but hasn't written anything yet,
    /// which is when the typing dots show.
    var isThinking: Bool { isSending && turns.last?.role == .user }

    static func systemPrompt(_ summary: String?) -> String {
        var prompt = """
        You are the coach inside Stride, an iPhone app that tracks steps, water, sleep, recovery and strain from Apple Health. \
        Recovery (1 to 99) compares this morning's heart rate variability and resting heart rate with the person's own 30-day normal. \
        Strain (0 to 100) is a heart-rate training load for the day. Sleep (0 to 100) scores duration, efficiency, deep and REM share, and bedtime consistency.

        Talk like a knowledgeable friend: warm, direct, specific. Keep replies short, usually two to five sentences, and use plain text without headings or tables. \
        Give one or two concrete things to do. If you're unsure, say so. \
        Do not diagnose, prescribe, or claim that a score measures medical fitness. You are not a doctor. For chest pain, fainting, a very high or irregular heart rate, or anything that sounds like a medical problem, tell them to contact a medical professional.
        """
        if let summary {
            prompt += "\n\nToday's data from the app (available only on this device):\n\(summary)"
        } else {
            prompt += "\n\nNo health summary is available. Never invent health readings or scores."
        }
        return prompt
    }

    /// Streams the on-device model's reply into a new turn as it's
    /// written. Returns false when the model isn't available or produced
    /// nothing, so the caller can answer with a quick tip instead.
    private func streamReply(to question: String, healthSummary: String?) async -> Bool {
#if canImport(FoundationModels)
        guard OnDeviceAI.isReady else { return false }
        if localSession == nil || sessionHealthSummary != healthSummary {
            localSession = LanguageModelSession(instructions: Self.systemPrompt(healthSummary))
            sessionHealthSummary = healthSummary
        }
        guard let localSession else { return false }
        let replyID = UUID()
        do {
            for try await snapshot in localSession.streamResponse(to: question) {
                let partial = snapshot.content
                if let index = turns.lastIndex(where: { $0.id == replyID }) {
                    turns[index].text = partial
                } else if !partial.isEmpty {
                    turns.append(Turn(id: replyID, role: .assistant, text: partial))
                }
            }
        } catch {
            // The model can become unavailable mid-reply. Start a fresh
            // session next time and keep whatever was already written.
            self.localSession = nil
        }
        guard let index = turns.lastIndex(where: { $0.id == replyID }) else { return false }
        let finished = turns[index].text.trimmingCharacters(in: .whitespacesAndNewlines)
        if finished.isEmpty {
            turns.remove(at: index)
            return false
        }
        turns[index].text = finished
        return true
#else
        return false
#endif
    }

    private static func quickTip(for question: String, healthSummary: String?) -> String {
        let text = question.lowercased()
        let summary = healthSummary ?? ""
        func reading(_ prefix: String) -> String? {
            summary.split(separator: "\n").first { $0.hasPrefix(prefix) }.map(String.init)
        }

        if text.contains("sleep") || text.contains("bed") {
            let sleep = reading("Sleep score:")
            return [sleep, "For tonight, keep your wake time steady and leave a quiet wind-down before bed. A single night is only one data point; look for patterns across the week."].compactMap { $0 }.joined(separator: "\n\n")
        }
        if text.contains("recover") || text.contains("train") || text.contains("strain") {
            let recovery = reading("Recovery:")
            return [recovery, "Use how you feel alongside the trend. If you're tired, an easy walk or rest is a sensible choice; don't use a score alone to decide whether to exercise."].compactMap { $0 }.joined(separator: "\n\n")
        }
        if text.contains("water") || text.contains("hydrat") || text.contains("drink") {
            let water = reading("Water so far:")
            return [water, "A few steady drinks through the day are easier to keep up with than catching up at night. Your goal is a reminder, not a medical target."].compactMap { $0 }.joined(separator: "\n\n")
        }
        if text.contains("walk") || text.contains("step") || text.contains("move") {
            let steps = reading("Steps so far:")
            return [steps, "Try a comfortable 10-minute walk, then check your progress. A short walk still counts, and you can split today's movement into smaller breaks."].compactMap { $0 }.joined(separator: "\n\n")
        }
        return "I can help with sleep, recovery, movement, water, and simple habit planning. Try one of the prompts above for a quick tip. Broader AI replies become available when Apple Intelligence is ready on this iPhone."
    }
}
