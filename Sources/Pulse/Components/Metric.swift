import SwiftUI

/// A small number with a label underneath, used in rows of supporting stats.
/// Shows an em-width dash when the value is unavailable, never a fake zero.
struct Metric: View {
    let value: String?
    let unit: String?
    let label: String

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value ?? "–")
                    .font(Typography.metric)
                    .contentTransition(.numericText())
                if let unit, value != nil {
                    Text(unit).font(Typography.label)
                }
            }
            .foregroundStyle(theme.primaryText)
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(theme.secondaryText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .accessibilityValue(value.map { "\($0) \(unit ?? "")" } ?? "Not available")
    }
}

/// Title + optional trailing control. Deliberately plain: the content below
/// carries the visual weight.
struct SectionHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: Trailing

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Typography.sectionTitle)
                .foregroundStyle(theme.primaryText)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            trailing
        }
    }
}

extension SectionHeader where Trailing == EmptyView {
    init(title: String) {
        self.init(title: title) { EmptyView() }
    }
}
