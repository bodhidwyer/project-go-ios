import AppIntents
import Foundation

/// Opens Stride on a given screen. Used by the widget's button, Siri and
/// Shortcuts ("Open Stride"). Lives in the shared module so the widget can
/// trigger it and the app runs it.
public struct OpenStrideIntent: AppIntent {
    public static var title: LocalizedStringResource { "Open Stride" }
    public static var description: IntentDescription { IntentDescription("Opens Stride on today's summary.") }
    public static var openAppWhenRun: Bool { true }

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        .result()
    }
}

/// Opens Stride's walk recorder. Used by the Control Center control and
/// the Action button.
public struct RecordWalkIntent: AppIntent {
    public static var title: LocalizedStringResource { "Record a Walk" }
    public static var description: IntentDescription { IntentDescription("Opens Stride ready to record a walk with GPS.") }
    public static var openAppWhenRun: Bool { true }

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & OpensIntent {
        .result(opensIntent: OpenURLIntent(StrideShared.url("walk")))
    }
}

/// Xcode's App Intents metadata step only looks inside the target it's
/// building. The app and the widget extension list this package so
/// OpenStrideIntent, which lives here in the shared framework, is found by
/// both: the widget's button and Siri need it. xtool builds skip that step,
/// so there the widget falls back to its widgetURL.
public struct StrideSharedIntents: AppIntentsPackage {}
