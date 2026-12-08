import SwiftUI
import ProjectGoKit

struct RootView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(PlanStore.self) private var plans
    @Environment(WalkConditionsStore.self) private var conditions
    @Environment(\.scenePhase) private var scenePhase

    @State private var tab: AppConfiguration.DeepLink = .today

    var body: some View {
        let theme = preferences.theme
        Group {
            if let screen = fixtureScreen {
                NavigationStack { screen }
            } else if preferences.snapshot.hasCompletedOnboarding {
                TabView(selection: $tab) {
                    TodayView()
                        .tabItem { Label("Today", systemImage: "figure.walk") }
                        .tag(AppConfiguration.DeepLink.today)
                    WaterView()
                        .tabItem { Label("Water", systemImage: "drop") }
                        .tag(AppConfiguration.DeepLink.water)
                    PlanView()
                        .tabItem { Label("Plan", systemImage: "map") }
                        .tag(AppConfiguration.DeepLink.plan)
                    InsightsView()
                        .tabItem { Label("Insights", systemImage: "chart.bar") }
                        .tag(AppConfiguration.DeepLink.insights)
                    SettingsView()
                        .tabItem { Label("You", systemImage: "person.crop.circle") }
                        .tag(AppConfiguration.DeepLink.settings)
                }
                .tint(theme.activity)
            } else {
                OnboardingView()
            }
        }
        .environment(\.theme, theme)
        .preferredColorScheme(theme.colorScheme)
        .onAppear {
            #if DEBUG
            // Screenshot runs pick the tab with -PGTab, which avoids the
            // system "Open in app?" prompt that a URL launch shows.
            if LaunchFixtures.isActive, let name = UserDefaults.standard.string(forKey: "PGTab"),
               let link = AppConfiguration.DeepLink(rawValue: name) {
                tab = link
            }
            #endif
        }
        .onOpenURL { url in
            if let link = url.host().flatMap(AppConfiguration.DeepLink.init(rawValue:)) { tab = link }
        }
        .onChange(of: goalMetToday) { _, met in
            Task { await ReminderScheduler().updateStreak(preferences.snapshot.reminders, goalMetToday: met) }
        }
        .onChange(of: widgetSnapshot) { _, snapshot in
            guard preferences.snapshot.hasCompletedOnboarding else { return }
            WidgetBridge.publish(snapshot)
        }
        .task(id: scenePhase) {
            guard scenePhase == .active, preferences.snapshot.hasCompletedOnboarding else { return }
            WidgetBridge.ingestPendingWater(into: hydration)
            await activity.refresh()
            plans.closeFinishedPlans()
            WidgetBridge.publish(widgetSnapshot)
            await ReminderScheduler().updateStreak(preferences.snapshot.reminders, goalMetToday: goalMetToday)
            await conditions.refresh(enabled: preferences.snapshot.walkSuggestionsUseLocation)
            await hydration.importFromHealth()
            await hydration.syncPendingToHealth()
        }
    }

    /// Screenshot runs can open a pushed screen directly with -PGScreen.
    private var fixtureScreen: AnyView? {
        #if DEBUG
        guard LaunchFixtures.isActive else { return nil }
        switch UserDefaults.standard.string(forKey: "PGScreen") {
        case "streak": return AnyView(StreaksView())
        case "achievements": return AnyView(AchievementsView())
        case "recap": return AnyView(RecapView())
        default: return nil
        }
        #else
        return nil
        #endif
    }

    private var goalMetToday: Bool {
        GoalProgress(value: activity.todaySteps ?? 0, goal: Double(preferences.stepGoal())).isComplete
    }

    private var widgetSnapshot: WidgetSnapshot {
        WidgetBridge.snapshot(preferences: preferences, activity: activity, hydration: hydration, plans: plans)
    }
}
