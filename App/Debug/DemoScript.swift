#if DEBUG
import Foundation

/// SCRIPTED TAPS FOR THE MOTION RECORDINGS.
///
/// Debug builds only. With fixture data on, `-PGDemo <name>` makes a screen
/// play a short script of the taps a person would make (open a score, pick
/// another day, add a drink), so the motion workflow can film transitions
/// that a plain launch never shows. Without the argument nothing runs.
enum DemoScript {
    static var name: String? {
        guard LaunchFixtures.isActive else { return nil }
        return UserDefaults.standard.string(forKey: "PGDemo")
    }

    /// Sleeps, and says whether the script should go on (it stops if the
    /// screen went away).
    static func wait(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }

    /// Where the first-frame marker goes: the app's own temporary folder,
    /// which the recording script finds with `simctl get_app_container`.
    static let firstFrameMarker = FileManager.default.temporaryDirectory.appending(path: "pg-first-frame")

    /// Leaves an empty marker file once the first screen is up. A cold
    /// launch on the CI simulator takes anything from 4 to 60 seconds, so the
    /// recording script waits for this file before it starts timing a clip.
    static func markFirstFrame() {
        guard LaunchFixtures.isActive else { return }
        try? Data().write(to: firstFrameMarker)
    }
}
#endif
