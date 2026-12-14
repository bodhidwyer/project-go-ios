import SwiftUI

@main
struct StrideApp: App {
    /// APNs registration and foreground banners (Features/Notifications).
    @UIApplicationDelegateAdaptor(StrideAppDelegate.self) private var appDelegate
    @State private var model: AppModel
    @State private var services: FeatureServices

    init() {
        let model = AppModel()
        let services = FeatureServices.live()
        _model = State(initialValue: model)
        _services = State(initialValue: services)
        // Here rather than in a view: when iOS or HealthKit wakes the app in
        // the background, no window is created, but this still runs.
        BackgroundRefresh.start(model: model, services: services)
    }

    var body: some Scene {
        WindowGroup {
            let stores = model.stores
            RootView()
                .id(model.generation)
                .environment(model)
                .environment(services)
                .environment(stores.preferences)
                .environment(stores.activity)
                .environment(stores.hydration)
                .environment(stores.plans)
                .environment(stores.scores)
                .environment(model.conditions)
                .environment(model.coach)
                .environment(model.router)
                .environment(model.walks)
                .environment(model.reviews)
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.taskID)) {
            await BackgroundRefresh.handleScheduledRefresh()
        }
    }
}
