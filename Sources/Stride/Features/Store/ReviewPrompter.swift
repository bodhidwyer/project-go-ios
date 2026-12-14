import Foundation
import Observation
import ProjectGoKit

/// Decides when to show Apple's rating prompt. Good moments (a step goal
/// met, a walk saved) are counted; `ReviewPromptPolicy` in ProjectGoKit says
/// when enough have happened. RootView shows the system prompt, which iOS
/// may still choose not to display.
@MainActor
@Observable
final class ReviewPrompter {
    /// True when the next calm moment should show the prompt.
    private(set) var readyToAsk = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let policy = ReviewPromptPolicy()

    private enum Key {
        static let firstUse = "review.firstUse"
        static let asks = "review.asks"
        static let moments = "review.moments"
        static let lastGoalDay = "review.lastGoalDay"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if defaults.object(forKey: Key.firstUse) == nil {
            defaults.set(Date.now.timeIntervalSince1970, forKey: Key.firstUse)
        }
    }

    func noteGoodMoment(now: Date = .now) {
        let moments = defaults.integer(forKey: Key.moments) + 1
        defaults.set(moments, forKey: Key.moments)
        let firstUse = Date(timeIntervalSince1970: defaults.double(forKey: Key.firstUse))
        let asks = (defaults.array(forKey: Key.asks) as? [Double] ?? []).map(Date.init(timeIntervalSince1970:))
        readyToAsk = policy.shouldAsk(now: now, firstUse: firstUse, previousAsks: asks, momentsSinceLastAsk: moments)
    }

    /// A step goal met. Counts once a day, however often the app opens.
    func noteGoalMet(on day: DayKey) {
        let stamp = "\(day.year)-\(day.month)-\(day.day)"
        guard defaults.string(forKey: Key.lastGoalDay) != stamp else { return }
        defaults.set(stamp, forKey: Key.lastGoalDay)
        noteGoodMoment()
    }

    /// Call right after showing the prompt.
    func didAsk(now: Date = .now) {
        var asks = defaults.array(forKey: Key.asks) as? [Double] ?? []
        asks.append(now.timeIntervalSince1970)
        defaults.set(asks.suffix(6).map { $0 }, forKey: Key.asks)
        defaults.set(0, forKey: Key.moments)
        readyToAsk = false
    }
}
