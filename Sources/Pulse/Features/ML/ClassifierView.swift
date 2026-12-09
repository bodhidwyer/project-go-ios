import PhotosUI
import SwiftUI
import UIKit

/// Classify a photo on device. Opened from Photos, or pick one here.
struct ClassifierView: View {
    @Environment(FeatureServices.self) private var services
    @State var image: UIImage?
    @State private var item: PhotosPickerItem?
    @State private var results: [Classification] = []
    @State private var error: String?
    @State private var isRunning = false

    init(image: UIImage? = nil) {
        _image = State(initialValue: image)
    }

    var body: some View {
        List {
            Section {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 280)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                let pickerTitle = image == nil ? "Choose a photo" : "Choose another photo"
                PhotosPicker(selection: $item, matching: .images) {
                    Label(pickerTitle, systemImage: "photo")
                }
            }

            Section {
                if isRunning { ProgressView() }
                if let error { Text(error).foregroundStyle(.secondary) }
                ForEach(results) { result in
                    HStack {
                        Text(result.label)
                        Spacer()
                        Text(result.confidence, format: .percent.precision(.fractionLength(0)))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("What's in it")
            } footer: {
                Text("Runs on this iPhone with \(services.classifier.modelName). Nothing is uploaded.")
            }
        }
        .navigationTitle("Classify")
        .task(id: imageID) { await run() }
        .onChange(of: item) { _, newItem in
            guard let newItem else { return }
            Task {
                image = await services.photos.loadImage(from: newItem)
            }
        }
    }

    private var imageID: ObjectIdentifier? {
        image.map { ObjectIdentifier($0) }
    }

    private func run() async {
        guard let image else { return }
        isRunning = true
        defer { isRunning = false }
        do {
            results = try await services.classifier.classify(image, top: 5)
            error = results.isEmpty ? "Nothing recognised with confidence." : nil
            services.haptics.notify(.success)
        } catch {
            self.error = error.localizedDescription
        }
    }
}
