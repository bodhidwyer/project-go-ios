import SwiftUI
import ProjectGoKit

/// Pick a day, week or year, see the card, share it as an image.
struct RecapView: View {
    @Environment(Preferences.self) private var preferences
    @Environment(ActivityStore.self) private var activity
    @Environment(HydrationStore.self) private var hydration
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
                    .clipShape(RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Radius.control, style: .continuous).strokeBorder(theme.rule))
                    .scaleEffect(previewScale, anchor: .top)
                    .frame(height: ShareCard.size.height * previewScale)
                    .accessibilityElement(children: .combine)

                if let image = render(card) {
                    ShareLink(item: image, preview: SharePreview(title, image: image)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(PrimaryButtonStyle(tint: theme.activity))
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
            stepGoals: preferences.snapshot.stepGoals,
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
            stepGoal: preferences.stepGoal()
        )
    }

    private func render(_ card: ShareCard) -> Image? {
        let renderer = ImageRenderer(content: card.environment(\.theme, theme))
        renderer.scale = 3
        renderer.proposedSize = ProposedViewSize(ShareCard.size)
        guard let image = renderer.uiImage else { return nil }
        return Image(uiImage: image)
    }
}
