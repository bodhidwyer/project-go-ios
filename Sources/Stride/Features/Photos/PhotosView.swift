import PhotosUI
import SwiftUI
import UIKit

/// Browse and pick photos, then classify one with the on-device model.
struct PhotosView: View {
    @Environment(FeatureServices.self) private var services
    @State private var selection: [PhotosPickerItem] = []
    @State private var images: [PickedImage] = []

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 4)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                PhotosPicker(selection: $selection, maxSelectionCount: 12, matching: .images) {
                    Label("Choose photos", systemImage: "photo.on.rectangle.angled")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                if services.photos.authorization != .authorized {
                    Button("Allow full library access") {
                        Task { await services.photos.requestAccess() }
                    }
                    .font(.app(.footnote))
                }

                if images.isEmpty {
                    ContentUnavailableView("No photos yet", systemImage: "photo", description: Text("Pick some to see them here. Tap one to find out what's in it."))
                }

                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(images) { picked in
                        NavigationLink {
                            ClassifierView(image: picked.image)
                        } label: {
                            Image(uiImage: picked.image)
                                .resizable()
                                .scaledToFill()
                                .frame(minWidth: 0, maxWidth: .infinity)
                                .frame(height: 110)
                                .clipped()
                        }
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Photos")
        .onChange(of: selection) { _, items in
            services.haptics.selection()
            Task {
                var loaded: [PickedImage] = []
                for item in items {
                    if let image = await services.photos.loadImage(from: item) {
                        loaded.append(PickedImage(image: image))
                    }
                }
                images = loaded
            }
        }
    }
}

struct PickedImage: Identifiable {
    let id = UUID()
    let image: UIImage
}
