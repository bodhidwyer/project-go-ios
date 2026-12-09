import AppIntents
import Foundation

/// Opens Pulse on a given screen. Used by the widget's button, Siri and
/// Shortcuts ("Open Pulse"). Lives in the shared module so the widget can
/// trigger it and the app runs it.
public struct OpenPulseIntent: AppIntent {
    public static var title: LocalizedStringResource { "Open Pulse" }
    public static var description: IntentDescription { IntentDescription("Opens Pulse on today's summary.") }
    public static var openAppWhenRun: Bool { true }

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult {
        .result()
    }
}
