import Foundation

/// The one-line read of the day at the top of Today. Worked out on the
/// device from the three scores; the AI coach is separate and optional.
public enum DailyBrief: Equatable, Sendable {
    /// Recovered well: a good day to go hard.
    case push
    /// Normal day: moderate effort.
    case steady
    /// Under-recovered: keep it light.
    case easy
    /// Already worked harder than recovery suggested.
    case enoughForToday
    /// Not enough history for recovery yet.
    case learning
    /// No heart or sleep data at all (no Watch, or access not granted).
    case stepsOnly

    public static func make(recovery: Int?, strain: Int?, hasRecoveryData: Bool) -> DailyBrief {
        guard hasRecoveryData else { return .stepsOnly }
        guard let recovery else { return .learning }
        if let strain, strain > targetStrain(recovery: recovery).upperBound { return .enoughForToday }
        switch recovery {
        case 67...: return .push
        case 34..<67: return .steady
        default: return .easy
        }
    }

    /// The strain range that suits a given recovery.
    public static func targetStrain(recovery: Int) -> ClosedRange<Int> {
        switch recovery {
        case 67...: 60...85
        case 34..<67: 40...65
        default: 15...40
        }
    }
}
