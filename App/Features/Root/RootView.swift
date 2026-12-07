import SwiftUI

struct RootView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(PlanStore.self) private var plans
    @Environment(\.scenePhase) private var scenePhase

    @State private var tab: AppConfiguration.DeepLink = .today

    var body: some View {
        let theme = preferences.theme
        Group {
            if preferences.snapshot.hasCompletedOnboarding {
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
        .onOpenURL { url in
            if let link = url.host().flatMap(AppConfiguration.DeepLink.init(rawValue:)) { tab = link }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active, preferences.snapshot.hasCompletedOnboarding else { return }
            await activity.refresh()
            plans.closeFinishedPlans()
            await hydration.importFromHealth()
            await hydration.syncPendingToHealth()
        }
    }
}
