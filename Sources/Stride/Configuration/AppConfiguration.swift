import Foundation

/// Everything brand-related lives here so the app name
/// can be swapped in one place. The display name shown under the icon comes
/// from `PG_DISPLAY_NAME` in project.yml.
enum AppConfiguration {
    static let productName = "Stride"
    static let shortName = "Stride"
    static let appGroup = "group.dev.projectgo.stride"
    static let urlScheme = "stride"

    enum DeepLink: String {
        case today, water, plan, insights, settings
        case sleep, recovery, strain, coach

        var url: URL { URL(string: "\(AppConfiguration.urlScheme)://\(rawValue)")! }
    }
}
