@preconcurrency import AVFoundation
import SwiftUI
import UIKit

struct CameraView: View {
    @Environment(FeatureServices.self) private var services
    @State private var status: String?
    @State private var isBusy = false

    private var camera: any CameraServicing { services.camera }

    var body: some View {
        ZStack(alignment: .bottom) {
            CameraPreview(session: camera.session)
                .ignoresSafeArea()
                .background(Color.black)

            VStack(spacing: 12) {
                if let status {
                    Text(status)
                        .font(.app(.footnote))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .glassSurface(in: Capsule(), fallback: Color.black.opacity(0.6))
                }
                HStack {
                    thumbnail
                    Spacer()
                    Button {
                        Task { await takePhoto() }
                    } label: {
                        Circle()
                            .strokeBorder(.white, lineWidth: 4)
                            .background(Circle().fill(.white.opacity(isBusy ? 0.3 : 0.9)).padding(6))
                            .frame(width: 76, height: 76)
                    }
                    .disabled(isBusy || !camera.isAuthorized)
                    .accessibilityLabel("Take photo")
                    Spacer()
                    Color.clear.frame(width: 56, height: 56)
                }
                .padding(.horizontal, 30)
            }
            .padding(.bottom, 30)
        }
        .navigationTitle("Camera")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .task {
            do { try await camera.prepare() } catch { status = error.localizedDescription }
        }
        .onDisappear { camera.stop() }
    }

    @ViewBuilder private var thumbnail: some View {
        if let photo = camera.lastPhoto {
            Image(uiImage: photo)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            Color.clear.frame(width: 56, height: 56)
        }
    }

    private func takePhoto() async {
        isBusy = true
        defer { isBusy = false }
        services.haptics.impact(.rigid)
        do {
            let data = try await camera.capture()
            try await camera.saveToPhotos(data)
            services.haptics.notify(.success)
            status = "Saved to Photos"
        } catch {
            services.haptics.notify(.error)
            status = error.localizedDescription
        }
    }
}

/// Shows the live camera feed.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
