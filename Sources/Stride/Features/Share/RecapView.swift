import SwiftUI
import ProjectGoKit

/// Pick a day, week or year, see the card, share it as an image.
struct RecapView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
    @Environment(ScoresStore.self) private var scores
    @Environment(\.theme) private var theme

    @State private var kind: PeriodKind = .week

    var body: some View {
        let card = makeCard()
        ScrollView {
            VStack(spacing: Space.l) {
                Picker("Recap", selection: $kind) {
                    Text("Today").tag(PeriodKind.day)
                    Text("This week").tag(PeriodKind.week)
                    Text("This year").tag(PeriodKind.year)
                }
                .pickerStyle(.segmented)

                card
                    .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(theme.primaryText.opacity(0.08)))
                    .shadow(color: .black.opacity(theme.colorScheme == .dark ? 0.5 : 0.12), radius: 24, y: 12)
                    .scaleEffect(previewScale, anchor: .top)
                    .frame(height: ShareCard.size.height * previewScale)
                    .accessibilityElement(children: .combine)

                if let image = render(card) {
                    ShareLink(item: image, preview: SharePreview(title, image: image)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: theme.buttonFill, label: theme.onButton))
                }
                Text("The image only includes what's on the card. Nothing is uploaded by the app.")
                    .font(Typography.caption)
                    .foregroundStyle(theme.canvasSecondaryText)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.xxl)
        }
        .background { AmbientBackdrop(tints: [theme.activity, theme.recovery, theme.sleep]) }
        .navigationTitle("Recap")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ScaledMetric private var previewScale: CGFloat = 0.9

    private var title: String {
        switch kind {
        case .day: "Today on \(AppConfiguration.productName)"
        case .year: "My year on \(AppConfiguration.productName)"
        default: "My week on \(AppConfiguration.productName)"
        }
    }

    private func makeCard() -> ShareCard {
        let today = activity.today
        let period = Period.containing(today, kind: kind)
        let water = hydration.dailyTotals(in: period.days.lowerBound...today)
        let recap = Recap(
            period: period,
            steps: activity.dailySteps,
            water: water,
            stepGoals: preferences.stepGoalHistory(from: period.days.lowerBound, through: today),
            waterGoals: preferences.snapshot.waterGoals,
            today: today
        )
        let unit = preferences.snapshot.distanceUnit
        let distance = activity.todayDistanceMetres.map { "\(unit.fromMetres($0).formatted(.number.precision(.fractionLength(1)))) \(unit.symbol)" }
        return ShareCard(
            recap: recap,
            theme: theme,
            volumeUnit: preferences.snapshot.volumeUnit,
            distanceText: kind == .day ? distance : nil,
            stepGoal: preferences.stepGoal(),
            scores: scoreSummary(for: period, today: today),
            currentStreak: activity.streak(goalForDay: preferences.stepGoal(on:), graceDay: preferences.snapshot.streakGraceAppliedTo).current
        )
    }

    /// The day's scores on a day card, the averages on a week card. A year
    /// card leaves them out: strain is only kept for the last two weeks.
    private func scoreSummary(for period: Period, today: DayKey) -> [ScoreKind: Int] {
        guard kind != .year else { return [:] }
        var result: [ScoreKind: Int] = [:]
        for scoreKind in ScoreKind.allCases {
            let series = scores.series(scoreKind)
            let values = period.days.days().filter { $0 <= today }.compactMap { series[$0] }
            guard !values.isEmpty else { continue }
            result[scoreKind] = Int((values.reduce(0, +) / Double(values.count)).rounded())
        }
        return result
    }

    private func render(_ card: ShareCard) -> Image? {
        let renderer = ImageRenderer(content: card.environment(\.theme, theme))
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(ShareCard.size)
        guard let image = renderer.uiImage else { return nil }
        return Image(uiImage: image)
    }
}
