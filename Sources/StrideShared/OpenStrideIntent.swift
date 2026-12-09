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
