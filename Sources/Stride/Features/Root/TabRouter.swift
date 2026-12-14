import Observation
import ProjectGoKit

enum AppTab: Hashable {
    case today, trends, tools, coach, you
}

/// Lets any screen switch tabs or open a screen on Today, e.g. the brief
/// card opening the coach, or a widget link opening water.
@MainActor
@Observable
final class TabRouter {
    var tab: AppTab = .today
    var todayPath: [TodayRoute] = []
    /// Set when a challenge link opens, so Trends shows the challenges.
    var showChallenges = false
    /// The walk recorder, over everything else.
    var showWalkRecorder = false

    func open(_ link: AppConfiguration.DeepLink) {
        switch link {
        case .today: tab = .today; todayPath = []
        case .water: tab = .today; todayPath = [.water]
        case .plan: tab = .today; todayPath = [.plan]
        case .insights: tab = .trends
        case .settings: tab = .you
        case .coach: tab = .coach
        case .sleep: tab = .today; todayPath = [.score(.sleep)]
        case .recovery: tab = .today; todayPath = [.score(.recovery)]
        case .strain: tab = .today; todayPath = [.score(.strain)]
        case .walk: showWalkRecorder = true
        // RootView opens the paywall sheet itself; the tab stays put.
        case .plus: break
        }
    }
}

enum TodayRoute: Hashable {
    /// A score's detail. `nil` day means today.
    case score(ScoreKind, DayKey? = nil)
    case water
    case plan
    case streak
}
