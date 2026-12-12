import StoreKit
import SwiftUI

/// The Stride Plus page. Opens as a sheet from any locked feature (leading
/// with that feature) and as a pushed page from Settings and Tools.
///
/// Layout follows the pricing-card rules from the owner's references: the
/// yearly plan is the default and carries the "Most popular" anchor, each
/// plan has one short line and its own button, the Plus card names only
/// the four headline features, and the full list sits underneath.
struct PaywallView: View {
    var feature: PlusFeature? = nil
    var isSheet = true

    @Environment(FeatureServices.self) private var services
    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var billing: Billing = .yearly
    @State private var buyingID: String?
    @State private var showManage = false
    @State private var trialEligible = false
    @State private var purchased = 0
    @Namespace private var billingPill

    enum Billing: String, CaseIterable, Identifiable {
        case monthly, yearly
        var id: String { rawValue }
        var title: String { self == .monthly ? "Monthly" : "Yearly" }
    }

    private var store: any PurchaseServicing { services.purchases }
    private var plus: PlusAccess { services.plus }
    private var monthly: Product? { store.product(StrideProducts.plusMonthly) }
    private var yearly: Product? { store.product(StrideProducts.plusYearly) }
    private var lifetime: Product? { store.product(StrideProducts.plusLifetime) }
    private var selectedPlan: Product? { billing == .yearly ? yearly : monthly }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                hero.entrance(0)
                if plus.isUnlocked {
                    unlockedCard.entrance(1)
                } else {
                    if let feature { featureCallout(feature).entrance(1) }
                    billingPicker.entrance(2)
                    plusCard.entrance(3)
                    lifetimeCard.entrance(4)
                    freeCard.entrance(5)
                    if let error = store.lastError, store.products.isEmpty, !store.isLoading {
                        Text(error)
                            .font(Typography.caption)
                            .foregroundStyle(theme.secondaryText)
                    }
                }
                fullList.entrance(6)
                footer
            }
            .padding(.horizontal, Space.page)
            .padding(.top, isSheet ? Space.xxl : Space.s)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .background { AmbientBackdrop(tints: theme.plusTints) }
        .overlay(alignment: .topTrailing) { if isSheet { closeButton } }
        .navigationTitle(isSheet ? "" : "Stride Plus")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await store.load()
            trialEligible = await yearly?.subscription?.isEligibleForIntroOffer ?? false
        }
        .manageSubscriptionsSheet(isPresented: $showManage)
    }

    // MARK: Sections

    private var closeButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "xmark")
                .font(.system(.body, weight: .semibold))
                .foregroundStyle(theme.primaryText)
                .frame(width: 44, height: 44)
                .glassSurface(in: Circle(), interactive: true, fallback: theme.card)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
        .padding(Space.m)
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            PlusBadge()
            Text("Stride\nPlus")
                .font(Typography.giant(64))
                .foregroundStyle(theme.primaryText)
                .accessibilityAddTraits(.isHeader)
            Text("Everything in Stride stays free. Plus adds the deeper layer: AI recaps written on your iPhone, long-range insights, reports and more ways to make the app yours.")
                .font(Typography.body)
                .foregroundStyle(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func featureCallout(_ feature: PlusFeature) -> some View {
        Card {
            HStack(alignment: .top, spacing: Space.s) {
                FeatureGlyph(symbol: feature.symbol, tint: theme.plusAccent, size: 44)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text("Unlock \(feature.title)")
                        .font(Typography.cardTitle)
                        .foregroundStyle(theme.primaryText)
                    Text(feature.blurb)
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private var billingPicker: some View {
        HStack(spacing: Space.xxs) {
            ForEach(Billing.allCases) { option in
                let selected = billing == option
                Button {
                    Haptics.tick()
                    withAnimation(Motion.resolve(Motion.glide, reduceMotion)) { billing = option }
                } label: {
                    HStack(spacing: Space.xs) {
                        Text(option.title)
                        if option == .yearly, let savings = yearlySavingsPercent {
                            Text("Save \(savings)%")
                                .font(.app(.caption2, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(theme.success.opacity(0.22), in: Capsule())
                                .foregroundStyle(theme.success)
                        }
                    }
                    .font(.app(.subheadline, weight: .semibold))
                    .foregroundStyle(selected ? theme.primaryText : theme.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background {
                        if selected {
                            Capsule()
                                .fill(theme.cardRaised)
                                .matchedGeometryEffect(id: "pill", in: billingPill)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(Space.xxs)
        .glassSurface(in: Capsule(), fallback: theme.card)
    }

    private var plusCard: some View {
        PlanCard(highlighted: true) {
            HStack {
                Text("Plus")
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.primaryText)
                Spacer()
                if billing == .yearly {
                    Text("Most popular")
                        .font(.app(.caption, weight: .bold))
                        .foregroundStyle(theme.onAccent)
                        .padding(.horizontal, Space.xs)
                        .padding(.vertical, Space.xxs)
                        .background(theme.plusAccent, in: Capsule())
                        .transition(.scale.combined(with: .opacity))
                }
            }
            priceLine(for: selectedPlan, unit: billing == .yearly ? "year" : "month")
            if billing == .yearly, let yearly {
                Text("\((yearly.price / 12).formatted(yearly.priceFormatStyle)) a month, billed once a year")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
            }
            Text("Every Plus feature. Cancel any time.")
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Everything in Free, plus:")
                    .font(.app(.footnote, weight: .semibold))
                    .foregroundStyle(theme.primaryText)
                ForEach(PlusFeature.headline) { item in
                    Label {
                        Text(item.title).font(Typography.label).foregroundStyle(theme.primaryText)
                    } icon: {
                        Image(systemName: item.symbol)
                            .font(.system(.footnote, weight: .semibold))
                            .foregroundStyle(theme.plusAccent)
                    }
                }
            }
            buyButton(for: selectedPlan, title: subscribeTitle, prominent: true)
        }
        .animation(Motion.resolve(Motion.glide, reduceMotion), value: billing)
    }

    private var lifetimeCard: some View {
        PlanCard(highlighted: false) {
            Text("Lifetime")
                .font(Typography.sectionTitle)
                .foregroundStyle(theme.primaryText)
            priceLine(for: lifetime, unit: nil)
            Text("Plus for good. Pay once, nothing renews.")
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
            buyButton(for: lifetime, title: "Buy lifetime", prominent: false)
        }
    }

    private var freeCard: some View {
        PlanCard(highlighted: false) {
            HStack {
                Text("Free")
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.primaryText)
                Spacer()
                Text("Your plan")
                    .font(Typography.caption)
                    .foregroundStyle(theme.secondaryText)
            }
            Text("Steps, water, sleep, recovery and strain scores, walking plans, streaks, widgets, the Watch app and the on-device coach. Free for good.")
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var unlockedCard: some View {
        Card(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(theme.plusAccent)
                    .symbolEffect(.bounce, value: purchased)
                Text("You have Stride Plus")
                    .font(Typography.sectionTitle)
                    .foregroundStyle(theme.primaryText)
                Text(plus.ownsLifetime ? "Yours for good. Thank you for backing Stride." : "Every feature below is unlocked. Thank you for backing Stride.")
                    .font(Typography.label)
                    .foregroundStyle(theme.secondaryText)
                if plus.hasSubscription {
                    Button("Manage subscription") { showManage = true }
                        .buttonStyle(ChipButtonStyle(tint: theme.plusAccent))
                }
            }
        }
    }

    private var fullList: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("All 25 Plus features")
                .font(Typography.sectionTitle)
                .foregroundStyle(theme.primaryText)
                .accessibilityAddTraits(.isHeader)
            ForEach(PlusFeature.Group.allCases) { group in
                Card {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Text(group.rawValue.uppercased())
                            .font(Typography.micro)
                            .tracking(1)
                            .foregroundStyle(theme.secondaryText)
                        ForEach(PlusFeature.allCases.filter { $0.group == group }) { item in
                            HStack(alignment: .top, spacing: Space.s) {
                                FeatureGlyph(symbol: item.symbol, tint: theme.plusAccent, size: 32)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(Typography.cardTitle)
                                        .foregroundStyle(theme.primaryText)
                                    Text(item.blurb)
                                        .font(Typography.caption)
                                        .foregroundStyle(theme.secondaryText)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.m) {
                Button("Restore purchases") {
                    Haptics.tick()
                    Task { await store.restore() }
                }
                Link("Terms of Use", destination: AppConfiguration.termsURL)
                Link("Privacy", destination: AppConfiguration.privacyURL)
            }
            .font(.app(.footnote, weight: .semibold))
            .tint(theme.plusAccent)

            Text("Payment is charged to your Apple Account when you confirm. Monthly and yearly plans renew automatically unless you cancel at least 24 hours before the period ends. Manage or cancel any time in Settings, under your name, then Subscriptions. Lifetime is a one-time purchase.")
                .font(Typography.caption)
                .foregroundStyle(theme.tertiaryText)
                .fixedSize(horizontal: false, vertical: true)

            #if DEBUG
            DebugPlusToggle()
            #endif
        }
    }

    // MARK: Pieces

    @ViewBuilder
    private func priceLine(for product: Product?, unit: String?) -> some View {
        if let product {
            HStack(alignment: .firstTextBaseline, spacing: Space.xxs) {
                Text(product.displayPrice)
                    .font(Typography.giant(44))
                    .foregroundStyle(theme.primaryText)
                    .contentTransition(.numericText())
                if let unit {
                    Text("/ \(unit)")
                        .font(Typography.label)
                        .foregroundStyle(theme.secondaryText)
                }
            }
            .accessibilityElement(children: .combine)
        } else {
            Text(store.isLoading ? "Loading price" : "Price shows once the App Store responds")
                .font(Typography.label)
                .foregroundStyle(theme.secondaryText)
        }
    }

    private func buyButton(for product: Product?, title: String, prominent: Bool) -> some View {
        Button {
            if let product { buy(product) }
        } label: {
            ZStack {
                Text(title).opacity(buyingID == product?.id && buyingID != nil ? 0 : 1)
                if buyingID != nil, buyingID == product?.id { ProgressView().tint(theme.onAccent) }
            }
        }
        .buttonStyle(PrimaryButtonStyle(tint: prominent ? theme.plusAccent : theme.cardRaised, label: prominent ? nil : theme.primaryText))
        .disabled(product == nil || buyingID != nil || !StrideProducts.plusPurchasesAvailable)
    }

    private var subscribeTitle: String {
        if billing == .yearly, trialEligible,
           let offer = yearly?.subscription?.introductoryOffer, offer.paymentMode == .freeTrial {
            return "Try \(offer.period.phrase) free"
        }
        return billing == .yearly ? "Start yearly plan" : "Start monthly plan"
    }

    /// How much cheaper a year is than twelve months, rounded down. Only
    /// shown once both prices have loaded and the saving is real.
    private var yearlySavingsPercent: Int? {
        guard let monthly, let yearly, monthly.price > 0 else { return nil }
        let fullYear = monthly.price * 12
        let ratio = (fullYear - yearly.price) / fullYear * 100
        let percent = NSDecimalNumber(decimal: ratio).intValue
        return percent >= 5 ? percent : nil
    }

    private func buy(_ product: Product) {
        guard buyingID == nil else { return }
        buyingID = product.id
        Haptics.commit()
        Task {
            let bought = await store.purchase(product)
            buyingID = nil
            guard bought else { return }
            Haptics.celebrate()
            purchased += 1
            if isSheet {
                try? await Task.sleep(for: .seconds(1.2))
                dismiss()
            }
        }
    }
}

#if DEBUG
/// Lets a test build act as if Plus were bought. Never compiled into
/// release builds.
struct DebugPlusToggle: View {
    @Environment(FeatureServices.self) private var services
    @Environment(\.theme) private var theme

    var body: some View {
        @Bindable var plus = services.plus
        Toggle("Unlock Plus on this iPhone (test builds only)", isOn: $plus.debugUnlocked)
            .font(Typography.caption)
            .tint(theme.plusAccent)
    }
}
#endif

/// A plan on the paywall. The highlighted one gets the accent outline.
private struct PlanCard<Content: View>: View {
    let highlighted: Bool
    @ViewBuilder var content: Content
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) { content }
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(
                in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous),
                tint: highlighted ? theme.plusAccent.opacity(0.14) : nil,
                fallback: highlighted ? theme.cardRaised : theme.card
            )
            .overlay {
                if highlighted {
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .strokeBorder(theme.plusAccent.opacity(0.7), lineWidth: 1.5)
                }
            }
    }
}

extension Product.SubscriptionPeriod {
    /// "1 week", "3 days".
    var phrase: String {
        let name: String = switch unit {
        case .day: "day"
        case .week: "week"
        case .month: "month"
        case .year: "year"
        @unknown default: "period"
        }
        return value == 1 ? "1 \(name)" : "\(value) \(name)s"
    }
}

/// Pushed from Settings, Tools and locked screens. The same page as the
/// paywall sheet, inside the navigation stack.
struct StoreView: View {
    var feature: PlusFeature? = nil

    var body: some View {
        PaywallView(feature: feature, isSheet: false)
    }
}
