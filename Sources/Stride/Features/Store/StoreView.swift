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
                    Text("Stride Supporter")
                        .font(.app(.title2, weight: .bold))
                    Text("A one-time purchase that supports development. Every feature stays free.")
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
                if store.isSupporter {
                    Label("You're a supporter. Thank you.", systemImage: "heart.fill")
                        .foregroundStyle(.pink)
                }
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
                        Button(product.displayPrice) {
                            services.haptics.impact(.medium)
                            Task {
                                let bought = await store.purchase(product)
                                services.haptics.notify(bought ? .success : .warning)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.isSupporter)
                    }
                }
            }

            Section {
                Button("Restore purchases") { Task { await store.restore() } }
            } footer: {
                Text("Purchases only work once Stride is signed with your paid team and the product \(StrideProducts.supporter) exists in App Store Connect.")
            }
        }
        .navigationTitle("Supporter")
        .task { await store.load() }
    }
}
