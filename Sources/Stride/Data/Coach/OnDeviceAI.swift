import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device language model, shared by the coach, the Today brief,
/// score explanations and the recaps. It's free, needs no API key and runs
/// without a network connection, so health numbers never leave the iPhone.
///
/// It needs an iPhone with Apple Intelligence switched on. Everywhere else
/// `write` returns nil and the caller shows its own plain-language
/// fallback, so no screen depends on the model being there.
@MainActor
enum OnDeviceAI {
    enum Status: Equatable {
        case ready
        /// The iPhone supports it but Apple Intelligence is off.
        case turnedOff
        /// The model is still downloading or preparing.
        case preparing
        /// This iPhone can't run it.
        case unsupported
    }

    static var status: Status {
        #if canImport(FoundationModels)
        let availability = SystemLanguageModel.default.availability
        if case .available = availability { return .ready }
        if case .unavailable(.appleIntelligenceNotEnabled) = availability { return .turnedOff }
        if case .unavailable(.modelNotReady) = availability { return .preparing }
        return .unsupported
        #else
        return .unsupported
        #endif
    }

    static var isReady: Bool { status == .ready }

    /// One line for the footnote under anything the model wrote.
    static var statusLine: String {
        switch status {
        case .ready: "Written on this iPhone by Apple Intelligence. Nothing was sent anywhere."
        case .turnedOff: "Turn on Apple Intelligence in Settings for written summaries. Until then you'll see a plain read of your numbers."
        case .preparing: "Apple Intelligence is still getting ready on this iPhone. Showing a plain read of your numbers for now."
        case .unsupported: "This iPhone can't run Apple Intelligence, so you'll see a plain read of your numbers."
        }
    }

    /// Shared ground rules for every prompt in the app.
    static let houseRules = """
    You write for Stride, an iPhone app that tracks steps, water, sleep, recovery and strain from Apple Health. \
    Recovery (1 to 99) compares this morning's heart rate variability and resting heart rate with the person's own 30-day normal. \
    Strain (0 to 100) is the day's heart-rate training load. Sleep (0 to 100) scores duration, efficiency, deep and REM share and bedtime consistency. \
    Write like a knowledgeable friend: warm, plain and specific. Use plain text with no headings, lists, emoji or markdown. \
    Use only the numbers you are given and never invent a reading. If something is missing, say so briefly. \
    Do not diagnose or give medical advice; for anything that sounds medical, suggest talking to a doctor.
    """

    /// Writes one piece of text from `prompt`, calling `onUpdate` with the
    /// text so far as it streams in. Returns the finished text, or nil when
    /// the model isn't available or fails, so the caller can fall back.
    static func write(
        task: String,
        prompt: String,
        temperature: Double = 0.5,
        onUpdate: (String) -> Void = { _ in }
    ) async -> String? {
        #if canImport(FoundationModels)
        guard isReady else { return nil }
        let session = LanguageModelSession(instructions: houseRules + "\n\n" + task)
        do {
            var latest = ""
            let stream = session.streamResponse(to: prompt, options: GenerationOptions(temperature: temperature))
            for try await snapshot in stream {
                latest = snapshot.content
                onUpdate(latest)
            }
            let finished = latest.trimmingCharacters(in: .whitespacesAndNewlines)
            return finished.isEmpty ? nil : finished
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }
}
