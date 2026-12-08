import SwiftUI
import ProjectGoKit

/// The last two weeks as a row of days under the title. Each day carries a
/// small ring for its step goal; tapping one shows that day on Today.
struct DayStrip: View {
    /// `nil` means today.
    @Binding var selection: DayKey?
    /// The side padding of the page around the strip. The strip scrolls out
    /// to the screen edges, with today's cell still lined up with the cards.
    var pageInset: CGFloat = Space.m
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let today = activity.today
        let days = (0..<14).reversed().map { today.adding(days: -$0) }
        let selected = selection ?? today
        ScrollView(.horizontal) {
            HStack(spacing: Space.xxs) {
                ForEach(days, id: \.self) { day in
                    Button {
                        guard day != selected else { return }
                        Haptics.tick()
                        withAnimation(Motion.resolve(Motion.swap, reduceMotion)) {
                            selection = day == today ? nil : day
                        }
                    } label: {
                        DayCell(day: day, fraction: fraction(on: day), isSelected: day == selected, isToday: day == today)
                    }
                    .buttonStyle(CardButtonStyle())
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, pageInset, for: .scrollContent)
        .defaultScrollAnchor(.trailing)
        .padding(.horizontal, -pageInset)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Last two weeks")
    }

    private func fraction(on day: DayKey) -> Double? {
        guard let steps = activity.steps(on: day) else { return nil }
        return GoalProgress(value: steps, goal: Double(preferences.stepGoal(on: day))).fraction
    }
}

private struct DayCell: View {
    let day: DayKey
    let fraction: Double?
    let isSelected: Bool
    let isToday: Bool
    @Environment(\.theme) private var theme

    var body: some View {
        let date = day.startDate()
        VStack(spacing: 6) {
            Text(date, format: .dateTime.weekday(.narrow))
                .font(Typography.micro)
                .foregroundStyle(isSelected ? theme.primaryText : theme.tertiaryText)
            ZStack {
                Circle()
                    .stroke(theme.activity.opacity(0.18), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: min(fraction ?? 0, 1))
                    .stroke(theme.activity, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text(date, format: .dateTime.day())
                    .font(.system(.footnote, design: .rounded, weight: isSelected ? .bold : .medium).monospacedDigit())
                    .foregroundStyle(isSelected ? theme.primaryText : theme.secondaryText)
            }
            .frame(width: 32, height: 32)
            Circle()
                .fill(isToday ? theme.activity : .clear)
                .frame(width: 4, height: 4)
        }
        .frame(width: 44)
        .padding(.vertical, 8)
        .background {
            if isSelected {
                Color.clear.glassSurface(in: Capsule(), tint: theme.activity.opacity(0.14), fallback: theme.cardRaised)
            }
        }
        .contentShape(Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isToday ? "Today" : date.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(fraction.map { "\(Int((min($0, 9.99) * 100).rounded())) percent of step goal" } ?? "No steps recorded")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
