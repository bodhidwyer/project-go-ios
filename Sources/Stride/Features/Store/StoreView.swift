import StoreKit
import SwiftUI

struct StoreView: View {
    @Environment(FeatureServices.self) private var services

    private var store: any PurchaseServicing { services.purchases }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    StrideLogoTile(size: 56)
                    Text("Stride Plus")
                        .font(.app(.title2, weight: .bold))
                    Text("A one-time unlock for advanced insights, personalized plans and expanded widgets. Existing Stride features remain free; Plus features are labeled here.")
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                if store.isSupporter {
                    Label("You're a Stride supporter. Thank you.", systemImage: "heart.fill")
                        .foregroundStyle(.pink)
                }
            }

            Section {
                ForEach(Self.shippedPlusFeatures, id: \.self) { feature in
                    Label(feature, systemImage: "checkmark.seal.fill")
                        .font(.app(.subheadline))
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Ready for Plus")
            } footer: {
                Text("These features unlock after Apple confirms your one-time Stride Plus purchase.")
            }

            Section {
                ForEach(Self.upcomingPlusFeatures, id: \.self) { feature in
                    Label(feature, systemImage: "lock.fill")
                        .font(.app(.subheadline))
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("In upcoming phases")
            } footer: {
                Text("We won't charge for features until they work end to end.")
            }

            Section("Products") {
                if store.isLoading {
                    ProgressView()
                } else if store.products.isEmpty {
                    Text(store.lastError ?? "No products available.")
                        .font(.app(.footnote))
                        .foregroundStyle(.secondary)
                }
                ForEach(store.products, id: \.id) { product in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(product.displayName)
                            Text(product.description).font(.app(.caption)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(StrideProducts.plusPurchasesAvailable ? product.displayPrice : "Coming soon") {
                            services.haptics.impact(.medium)
                            Task {
                                let bought = await store.purchase(product)
                                services.haptics.notify(bought ? .success : .warning)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.isSupporter || !StrideProducts.plusPurchasesAvailable)
                    }
                }
            }

            Section {
                Button("Restore purchases") { Task { await store.restore() } }
            } footer: {
                Text("One-time purchase. Payment is charged to your Apple Account after confirmation. Restore purchases if you already own Stride Plus. Existing purchases of \(StrideProducts.supporter) remain restorable.")
            }
        }
        .navigationTitle("Supporter")
        .task { await store.load() }
    }

    private static let shippedPlusFeatures = [
        "Custom Today dashboard order",
        "Saved dashboard layouts",
        "Weekly on-device AI recap",
        "Monthly on-device AI narrative",
        "Weekly Coach habit experiments",
        "Adaptive hydration goal suggestion",
        "Bedtime and wind-down reminder",
        "90-day personal baselines",
        "Sleep, movement and recovery correlations",
        "Training-load and recovery calendar",
        "Saved walking plan presets",
        "CSV history export",
        "Shareable PDF activity report",
        "Advanced weekly and annual reports",
        "Custom widget metrics and layouts",
        "Widget color packs: Ocean, Sunset and Forest",
        "Year-over-year personal comparison",
        "Seasonal steps and hydration baseline",
        "13-month sleep stage and recovery trends",
        "Recovery-aware training blocks",
        "On-device Coach conversation library",
        "Walking plans with saved schedule windows"
    ]

    private static let upcomingPlusFeatures = [
        "Watch heart-rate-zone walk sessions",
        "Background route and pace history",
        "Private challenge groups",
    ]
}
