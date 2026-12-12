import CoreLocation
import MapKit
import SwiftUI

/// Your current location on a map.
struct LocationView: View {
    @Environment(FeatureServices.self) private var services
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @Namespace private var mapScope

    private var location: any LocationServicing { services.location }

    var body: some View {
        ZStack(alignment: .bottom) {
            Map(position: $position, scope: mapScope) {
                UserAnnotation()
            }
            .mapControls {
                MapCompass(scope: mapScope)
                MapScaleView(scope: mapScope)
            }
            .overlay(alignment: .topTrailing) {
                MapUserLocationButton(scope: mapScope)
                    .padding()
            }
            .mapScope(mapScope)
            .ignoresSafeArea(edges: .bottom)

            panel
                .padding()
        }
        .navigationTitle("Location")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if location.authorization == .notDetermined { location.requestWhenInUse() }
            location.start()
        }
        .onDisappear { location.stop() }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 10) {
            switch location.authorization {
            case .notDetermined:
                Button("Allow location") {
                    services.haptics.impact(.light)
                    location.requestWhenInUse()
                }
                .buttonStyle(.borderedProminent)
            case .denied, .restricted:
                Text("Location is off for Stride. Turn it on in Settings > Privacy & Security > Location Services.")
                    .font(.app(.footnote))
            default:
                if let fix = location.lastLocation {
                    Text(String(format: "%.5f, %.5f", fix.coordinate.latitude, fix.coordinate.longitude))
                        .font(.app(.headline).monospacedDigit())
                    Text("Accurate to about \(Int(fix.horizontalAccuracy)) m")
                        .font(.app(.caption))
                        .foregroundStyle(.secondary)
                } else {
                    Text("Finding you...").foregroundStyle(.secondary)
                }
                Toggle("Keep tracking in the background", isOn: Binding(
                    get: { location.isTrackingInBackground },
                    set: { on in
                        services.haptics.selection()
                        location.setBackgroundTracking(on)
                    }
                ))
                .font(.app(.subheadline))
            }
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassSurface(in: RoundedRectangle(cornerRadius: 22, style: .continuous), fallback: Color(.secondarySystemBackground))
    }
}
