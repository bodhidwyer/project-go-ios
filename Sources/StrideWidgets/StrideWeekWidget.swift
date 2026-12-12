import StrideShared
import SwiftUI
import WidgetKit

/// "This week": the last seven days of steps as bars against the goal,
/// with today's three scores and the streak. A Stride Plus widget. Without
/// Plus it shows its outline behind a lock and opens the paywall when
/// tapped, so nobody sees numbers they haven't unlocked.
struct StrideWeekWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StrideWeek", provider: StrideStatusProvider()) { entry in
            StrideWeekView(state: entry.state.current())
                .containerBackground(for: .widget) { WidgetBackdrop() }
                .widgetURL(StrideShared.url(entry.state.isPlus == true ? "insights" : "plus"))
        }
        .configurationDisplayName("This week")
        .description("Seven days of steps, today's scores and your streak. Stride Plus.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct StrideWeekView: View {
    let state: StrideWidgetState
    @Environment(\.widgetFamily) private var family

    private var unlocked: Bool { state.isPlus == true }
    private var days: [Int?] {
        let saved = state.weekSteps ?? []
        let padded = Array(repeating: Int?.none, count: max(0, 7 - saved.count)) + saved
        return Array(padded.suffix(7))
    }

    var body: some View {
        ZStack {
            content
                .blur(radius: unlocked ? 0 : 6)
                .opacity(unlocked ? 1 : 0.45)
                .accessibilityHidden(!unlocked)
            if !unlocked { lock }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: family == .systemLarge ? 14 : 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("This week")
                    .font(.geist(15, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                if state.streak > 0 {
                    Label("\(state.streak)", systemImage: "flame.fill")
                        .font(.geist(13, weight: .semibold))
                        .foregroundStyle(WidgetPalette.steps)
                        .accessibilityLabel("\(state.streak) day streak")
                }
            }
            HStack(alignment: .bottom, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(average.map { $0.formatted() } ?? "—")
                        .font(.geist(family == .systemLarge ? 40 : 30, weight: .bold))
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(.white)
                        .privacySensitive()
                    Text("daily average")
                        .font(.geist(11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
                bars
            }
            if family == .systemLarge {
                Divider().overlay(.white.opacity(0.15))
                scores
            } else {
                scoresCompact
            }
        }
    }

    private var average: Int? {
        let known = days.compactMap { $0 }
        guard !known.isEmpty else { return nil }
        return known.reduce(0, +) / known.count
    }

    private var bars: some View {
        let peak = Double(max(state.stepGoal, days.compactMap { $0 }.max() ?? 0, 1))
        return GeometryReader { proxy in
            let goalY = proxy.size.height * (1 - Double(state.stepGoal) / peak)
            ZStack(alignment: .topLeading) {
                HStack(alignment: .bottom, spacing: 5) {
                    ForEach(Array(days.enumerated()), id: \.offset) { index, steps in
                        let isToday = index == days.count - 1
                        let met = (steps ?? 0) >= state.stepGoal
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(steps == nil ? Color.white.opacity(0.12) : WidgetPalette.steps.opacity(met || isToday ? 1 : 0.55))
                            .frame(height: steps.map { max(4, proxy.size.height * Double($0) / peak) } ?? 4)
                            .frame(maxHeight: .infinity, alignment: .bottom)
                    }
                }
                Rectangle()
                    .fill(.white.opacity(0.35))
                    .frame(height: 1)
                    .offset(y: goalY)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Steps, last seven days")
        .accessibilityValue(days.map { $0.map { "\($0)" } ?? "no data" }.joined(separator: ", "))
    }

    private var scoresCompact: some View {
        HStack(spacing: 12) {
            scoreChip("Sleep", state.sleepScore, symbol: "moon.fill")
            scoreChip("Recovery", state.recoveryScore, symbol: "heart.fill")
            scoreChip("Strain", state.strainScore, symbol: "flame.fill")
        }
    }

    private var scores: some View {
        VStack(alignment: .leading, spacing: 10) {
            scoresCompact
            if let brief = state.brief {
                Text(brief)
                    .font(.geist(13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
            }
        }
    }

    private func scoreChip(_ title: String, _ value: Int?, symbol: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.7))
            Text(value.map(String.init) ?? "—")
                .font(.geist(13, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .privacySensitive()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value.map(String.init) ?? "No data")
    }

    private var lock: some View {
        VStack(spacing: 6) {
            Image(systemName: "lock.fill")
                .font(.system(size: 18, weight: .semibold))
            Text("Stride Plus")
                .font(.geist(15, weight: .semibold))
            Text("Tap to unlock this widget")
                .font(.geist(11, weight: .medium))
                .opacity(0.75)
        }
        .foregroundStyle(.white)
    }
}
