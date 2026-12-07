import SwiftUI

@main
struct ProjectGoWatchApp: App {
    @State private var model = WatchModel()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(model)
                .environment(\.theme, model.theme)
        }
    }
}
