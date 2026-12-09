import SwiftUI

@main
struct StrideApp: App {
    /// APNs registration and foreground banners (Features/Notifications).
    @UIApplicationDelegateAdaptor(StrideAppDelegate.self) private var appDelegate
    @State private var model = AppModel()
    @State private var services = FeatureServices.live()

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
        }
    }
}
