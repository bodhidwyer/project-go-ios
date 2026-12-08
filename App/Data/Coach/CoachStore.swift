import Foundation
import Observation

/// The coach conversation. Kept in memory only: closing the app clears it.
@MainActor
@Observable
final class CoachStore {
    struct Turn: Identifiable, Equatable {
        enum Role: String { case user, assistant }
        let id = UUID()
        let role: Role
        let text: String
        /// What goes back to the API for this turn.
        let content: JSONValue
    }

    private(set) var turns: [Turn] = []
    private(set) var isSending = false
    private(set) var errorMessage: String?
    private(set) var hasKey = KeychainStore.readKey() != nil

    func saveKey(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 20, !trimmed.contains(" ") else { return false }
        let saved = KeychainStore.saveKey(trimmed)
        hasKey = saved
        errorMessage = nil
        return saved
    }

    func removeKey() {
        KeychainStore.deleteKey()
        hasKey = false
        turns = []
    }

    func clear() {
        turns = []
        errorMessage = nil
    }

    /// - Parameter healthSummary: today's numbers, only when the person has
    ///   switched on sharing. `nil` means the coach sees none.
    func send(_ text: String, healthSummary: String?) async {
        let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isSending, let key = KeychainStore.readKey() else { return }
        errorMessage = nil
        turns.append(Turn(role: .user, text: question, content: .string(question)))
        isSending = true
        defer { isSending = false }

        let messages: [JSONValue] = turns.map { .object(["role": .string($0.role.rawValue), "content": $0.content]) }
        do {
            let reply = try await CoachClient(apiKey: key).send(system: Self.systemPrompt(healthSummary), messages: messages)
            turns.append(Turn(role: .assistant, text: reply.text.isEmpty ? "I don't have an answer for that one." : reply.text, content: reply.content))
        } catch let failure as CoachClient.Failure {
            turns.removeLast()
            errorMessage = switch failure {
            case .badKey: "That API key didn't work. Check it in the coach settings."
            case .rateLimited: "Too many requests right now. Try again in a minute."
            case .overloaded: "The coach is busy. Try again shortly."
            case .refused: "The coach can't help with that one."
            case .network: "No connection. Check your internet and try again."
            case .unexpected(let code): "Something went wrong (\(code)). Try again."
            }
            if failure == .badKey { hasKey = KeychainStore.readKey() != nil }
        } catch {
            turns.removeLast()
            errorMessage = "Something went wrong. Try again."
        }
    }

    static func systemPrompt(_ summary: String?) -> String {
        var prompt = """
        You are the coach inside PROJECT GO, an iPhone app that tracks steps, water, sleep, recovery and strain from Apple Health. \
        Recovery (1 to 99) compares this morning's heart rate variability and resting heart rate with the person's own 30-day normal. \
        Strain (0 to 100) is a heart-rate training load for the day. Sleep (0 to 100) scores duration, efficiency, deep and REM share, and bedtime consistency.

        Talk like a knowledgeable friend: warm, direct, specific. Keep replies short, usually two to five sentences, and use plain text without headings or tables. \
        Give one or two concrete things to do. If you're unsure, say so. \
        You are not a doctor. For chest pain, fainting, a very high or irregular heart rate, or anything that sounds like a medical problem, tell them to contact a medical professional.
        """
        if let summary {
            prompt += "\n\nToday's data from the app (the person chose to share it):\n\(summary)"
        } else {
            prompt += "\n\nThe person hasn't shared their health data with you. If a question needs it, say they can switch on sharing in the coach settings."
        }
        return prompt
    }
}
