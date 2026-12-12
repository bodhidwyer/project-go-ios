import SwiftUI
import ProjectGoKit

extension WalkWindow {
    /// Why this time, in plain words. Weather reasons only appear when the
    /// forecast behind them exists, which the recommender already guarantees.
    var explanation: String {
        switch reason {
        case .goldenHour: return "Golden hour, soft light"
        case .cooler:
            if let temperatureCelsius {
                return "Cooler, around \(Measurement(value: temperatureCelsius, unit: UnitTemperature.celsius).formatted(.measurement(width: .narrow, numberFormatStyle: .number.precision(.fractionLength(0)))))"
            }
            return "Cooler than midday"
        case .beforeRain: return "Dry now, rain likely after"
        case .fitsGoal:
            return coversRemaining ? "Covers the rest of today's target" : "Adds about \(steps.formatted()) steps"
        }
    }
}

extension WalkWindow.Reason {
    var symbol: String {
        switch self {
        case .goldenHour: "sun.horizon"
        case .cooler: "thermometer.low"
        case .beforeRain: "cloud.drizzle"
        case .fitsGoal: "figure.walk"
        }
    }
}

extension WalkConditionsStore {
    func request(remainingSteps: Int, pace: WalkingPace = .steady, preferredHours: ClosedRange<Int>) -> WalkWindowRequest {
        WalkWindowRequest(
            now: .now,
            remainingSteps: remainingSteps,
            pace: pace,
            preferredHours: preferredHours,
            sunrise: sunrise,
            sunset: sunset,
            forecast: forecast
        )
    }
}

/// Today's suggested walking times, on a sheet surface.
struct WalkWindowsList: View {
    let windows: [WalkWindow]
    @Environment(WalkConditionsStore.self) private var conditions
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            SectionHeader(title: "Good times to walk")
            if windows.isEmpty {
                Text("Nothing left to suggest today.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
            }
            ForEach(windows) { window in
                HStack(spacing: Space.s) {
                    Image(systemName: window.reason.symbol)
                        .font(.system(.title3))
                        .foregroundStyle(theme.primaryText)
                        .frame(width: 32)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(window.start.formatted(date: .omitted, time: .shortened)) · \(window.minutes) min")
                            .font(Typography.label.weight(.semibold))
                            .foregroundStyle(theme.primaryText)
                        Text(window.explanation)
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            WeatherAttribution()
        }
    }
}

/// Apple's required credit for WeatherKit data. Only shown when a forecast
/// was actually used.
struct WeatherAttribution: View {
    @Environment(WalkConditionsStore.self) private var conditions
    @Environment(\.theme) private var theme

    var body: some View {
        if conditions.status == .ready, let attribution = conditions.attribution {
            HStack(spacing: Space.xs) {
                Text("\u{F8FF} Weather")
                    .font(Typography.caption.weight(.semibold))
                Link("Data sources", destination: attribution.legal)
                    .font(Typography.caption)
            }
            .foregroundStyle(theme.secondaryText)
        }
    }
}
