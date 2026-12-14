import Foundation

/// Everything brand-related lives here so the app name
/// can be swapped in one place. The display name shown under the icon comes
/// from `PG_DISPLAY_NAME` in project.yml.
enum AppConfiguration {
    static let productName = "Stride"
    static let shortName = "Stride"
    static let appGroup: String = {
        // xtool's development signing prefixes IDs (XTL-<team>.dev.projectgo.stride)
        // and registers the App Group as group.<that prefix>. Deriving the group
        // from the running bundle ID matches both that and the App Store
        // build (group.dev.projectgo.stride), for the app and every extension.
        let fallback = "group.dev.projectgo.stride"
        guard let id = Bundle.main.bundleIdentifier,
              let range = id.range(of: "dev.projectgo.stride") else { return fallback }
        return "group." + id[..<range.upperBound]
    }()
    static let urlScheme = "stride"

    /// Served from the repo's GitHub Pages site (web/).
    static let privacyURL = URL(string: "https://bodhidwyer.github.io/project-go-ios/privacy/")!
    static let supportURL = URL(string: "https://bodhidwyer.github.io/project-go-ios/support/")!
    /// Apple's standard licence agreement, which subscriptions use unless
    /// App Store Connect has a custom one.
    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    enum DeepLink: String {
        case today, water, plan, insights, settings
        case sleep, recovery, strain, coach
        /// Opens the walk recorder (Start a Walk shortcut, Live Activity).
        case walk
        /// Opens the Stride Plus paywall (from a locked widget).
        case plus

        var url: URL { URL(string: "\(AppConfiguration.urlScheme)://\(rawValue)")! }
    }
}
