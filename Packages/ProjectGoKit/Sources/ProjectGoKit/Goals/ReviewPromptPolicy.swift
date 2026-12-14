import Foundation

/// When Stride may ask for an App Store rating.
///
/// Only after something went well (a goal met, a walk saved), never in the
/// first few days, and rarely. iOS also caps the system prompt at three
/// showings a year, but Stride asks less often than that on its own.
public struct ReviewPromptPolicy: Sendable, Equatable {
    /// Days after first use before the first ask.
    public var settlingDays: Int = 3
    /// Good moments needed since the last ask.
    public var momentsNeeded: Int = 3
    /// Days between two asks.
    public var spacingDays: Int = 120
    /// Asks allowed in any 365 days.
    public var yearlyLimit: Int = 2

    public init() {}

    public func shouldAsk(now: Date, firstUse: Date, previousAsks: [Date], momentsSinceLastAsk: Int, calendar: Calendar = .current) -> Bool {
        guard momentsSinceLastAsk >= momentsNeeded else { return false }
        guard let settled = calendar.date(byAdding: .day, value: settlingDays, to: firstUse), now >= settled else { return false }
        if let last = previousAsks.max(),
           let next = calendar.date(byAdding: .day, value: spacingDays, to: last),
           now < next {
            return false
        }
        guard let yearAgo = calendar.date(byAdding: .day, value: -365, to: now) else { return false }
        return previousAsks.filter { $0 > yearAgo }.count < yearlyLimit
    }
}
