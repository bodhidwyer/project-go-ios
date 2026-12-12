import ARKit
import RealityKit
import SwiftUI
import UIKit

/// The AR tab: find a flat surface and tap to place a Stride marker on it.
struct ARTabView: View {
    @Environment(FeatureServices.self) private var services
    @State private var placed = 0
    @State private var clearToken = 0

    var body: some View {
        NavigationStack {
            Group {
                if ARWorldTrackingConfiguration.isSupported {
                    ZStack(alignment: .bottom) {
                        ARPlacementContainer(placed: $placed, clearToken: clearToken) {
                            services.haptics.impact(.medium)
                        }
                        .ignoresSafeArea()

                        HStack {
                            Text(placed == 0 ? "Point at the floor or a table, then tap." : "\(placed) placed")
                                .font(.app(.subheadline, weight: .semibold))
                            Spacer()
                            if placed > 0 {
                                Button("Clear") {
                                    services.haptics.impact(.light)
                                    clearToken += 1
                                    placed = 0
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding()
                        .glassSurface(in: Capsule(), fallback: Color(.secondarySystemBackground))
                        .padding()
                    }
                } else {
                    ContentUnavailableView("AR isn't available", systemImage: "arkit", description: Text("This device can't run ARKit world tracking."))
                }
            }
            .navigationTitle("AR")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
        }
    }
}

/// RealityKit's ARView with plane detection and tap-to-place.
struct ARPlacementContainer: UIViewRepresentable {
    @Binding var placed: Int
    var clearToken: Int
    var onPlace: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero)
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        config.environmentTexturing = .automatic
        view.session.run(config)

        // The standard "move your phone" coaching overlay.
        let coaching = ARCoachingOverlayView()
        coaching.session = view.session
        coaching.goal = .horizontalPlane
        coaching.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(coaching)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
        view.addGestureRecognizer(tap)
        context.coordinator.view = view
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.lastClearToken != clearToken {
            context.coordinator.lastClearToken = clearToken
            context.coordinator.removeAll()
        }
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        view.session.pause()
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: ARPlacementContainer
        weak var view: ARView?
        var lastClearToken = 0
        private var anchors: [AnchorEntity] = []

        init(_ parent: ARPlacementContainer) {
            self.parent = parent
            self.lastClearToken = parent.clearToken
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view else { return }
            let point = gesture.location(in: view)
            guard let hit = view.raycast(from: point, allowing: .estimatedPlane, alignment: .horizontal).first else { return }
            let anchor = AnchorEntity(world: hit.worldTransform)
            anchor.addChild(Self.makeMarker())
            view.scene.addAnchor(anchor)
            anchors.append(anchor)
            parent.placed += 1
            parent.onPlace()
        }

        func removeAll() {
            anchors.forEach { $0.removeFromParent() }
            anchors.removeAll()
        }

        /// A rounded white block with a black base, echoing the logo tile.
        private static func makeMarker() -> Entity {
            let root = Entity()
            let base = ModelEntity(
                mesh: .generateBox(width: 0.12, height: 0.02, depth: 0.12, cornerRadius: 0.01),
                materials: [SimpleMaterial(color: .black, roughness: 0.4, isMetallic: false)]
            )
            base.position.y = 0.01
            let orb = ModelEntity(
                mesh: .generateSphere(radius: 0.035),
                materials: [SimpleMaterial(color: .white, roughness: 0.15, isMetallic: true)]
            )
            orb.position.y = 0.055
            root.addChild(base)
            root.addChild(orb)
            return root
        }
    }
}
