import SwiftUI

@main
struct ProjectGoWatchApp: App {
    @State private var model: WatchModel

    init() {
        // Geist ships inside the Watch app; register it before the first frame.
        StrideFonts.register()
        let model = WatchModel()
        _model = State(initialValue: model)
        WatchBackgroundRefresh.start(model: model)
    }

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environment(model)
                .environment(\.theme, model.theme)
        }
        .backgroundTask(.appRefresh(WatchBackgroundRefresh.taskID)) {
            await WatchBackgroundRefresh.handleScheduledRefresh()
        }
        .backgroundTask(.watchConnectivity) {
            await WatchBackgroundRefresh.receive()
        }
    }
}
