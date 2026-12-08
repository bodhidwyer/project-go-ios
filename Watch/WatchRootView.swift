import SwiftUI
import ProjectGoKit

struct WatchRootView: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var page = WatchRootView.initialPage

    private static var initialPage: Int {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "PGPage") == "water" ? 1 : 0
        #else
        return 0
        #endif
    }

    var body: some View {
        TabView(selection: $page) {
            StepsPage().tag(0)
            WaterPage().tag(1)
        }
        .tabViewStyle(.verticalPage)
        .task { await model.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await model.refresh() } }
        }
    }
}

private struct StepsPage: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Steps", systemImage: "figure.walk")
                .font(Typography.micro)
                .foregroundStyle(theme.canvasSecondaryText)
            Text(model.steps.map { Int($0).formatted() } ?? "–")
                .font(Typography.hero(40))
                .foregroundStyle(theme.canvasText)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .contentTransition(.numericText(value: model.steps ?? 0))
            TrackBar(fraction: model.stepProgress.fraction, tint: theme.activity, track: theme.rule, segments: 12, height: 8)
            Text(model.stepProgress.isComplete
                 ? "Goal reached"
                 : "\(Int(model.stepProgress.remaining).formatted()) to go")
                .font(Typography.caption)
                .foregroundStyle(theme.canvasSecondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .containerBackground(theme.canvas.gradient, for: .tabView)
        .accessibilityElement(children: .combine)
    }
}

private struct WaterPage: View {
    @Environment(WatchModel.self) private var model
    @Environment(\.theme) private var theme

    var body: some View {
        let unit = model.settings.volumeUnit
        let servings: [Double] = unit == .fluidOunces ? [237, 473] : [250, 500]
        VStack(alignment: .leading, spacing: 6) {
            Label("Water", systemImage: "drop.fill")
                .font(Typography.micro)
                .foregroundStyle(theme.canvasSecondaryText)
            Text(model.waterMillilitres.map { VolumeFormat.short($0, unit) } ?? "–")
                .font(Typography.hero(32))
                .foregroundStyle(theme.canvasText)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            TrackBar(fraction: model.waterProgress.fraction, tint: theme.hydration, track: theme.rule, segments: 10, height: 6)
            HStack(spacing: 6) {
                ForEach(servings, id: \.self) { amount in
                    Button {
                        Task { await model.logWater(amount) }
                    } label: {
                        Text("+\(VolumeFormat.short(amount, unit))")
                            .font(.system(.footnote, weight: .bold).monospacedDigit())
                            .frame(maxWidth: .infinity)
                    }
                    .tint(theme.hydration)
                    .accessibilityLabel("Log \(VolumeFormat.spoken(amount, unit))")
                }
            }
            if let message = model.message {
                Text(message).font(Typography.caption).foregroundStyle(theme.warning)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .containerBackground(theme.canvas.gradient, for: .tabView)
    }
}
