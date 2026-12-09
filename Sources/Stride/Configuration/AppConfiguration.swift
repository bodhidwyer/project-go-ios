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

    enum DeepLink: String {
        case today, water, plan, insights, settings
        case sleep, recovery, strain, coach

        var url: URL { URL(string: "\(AppConfiguration.urlScheme)://\(rawValue)")! }
    }
}
