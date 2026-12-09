import CoreML
import Foundation
import UIKit
import Vision

struct Classification: Identifiable, Sendable {
    var id: String { label }
    let label: String
    let confidence: Double
}

/// Says what's in a photo, on device.
protocol ImageClassifying: Sendable {
    /// Which model answered: "Apple Vision" or a bundled Core ML model.
    var modelName: String { get }
    func classify(_ image: UIImage, top: Int) async throws -> [Classification]
}

enum ClassifierError: LocalizedError {
    case unreadableImage
    var errorDescription: String? { "Stride couldn't read that image." }
}

/// Uses a compiled Core ML model if one is bundled (`StrideClassifier.mlmodelc`
/// copied to the app root), otherwise Vision's built-in image classifier,
/// which is itself a Core ML model that ships with iOS.
///
/// Why no bundled model by default: a `.mlmodel` has to be compiled to
/// `.mlmodelc` with Xcode's `coremlc`, which doesn't run on Linux. Compile
/// one on any Mac (`xcrun coremlcompiler compile Model.mlmodel .`), add the
/// folder to `resources:` in xtool.yml, and this picks it up.
struct VisionImageClassifier: ImageClassifying {
    static let bundledModelName = "StrideClassifier"

    var modelName: String {
        Self.bundledModelURL == nil ? "Apple Vision classifier (Core ML, built in)" : "\(Self.bundledModelName) (bundled Core ML)"
    }

    private static var bundledModelURL: URL? {
        Bundle.main.url(forResource: bundledModelName, withExtension: "mlmodelc")
    }

    func classify(_ image: UIImage, top: Int = 5) async throws -> [Classification] {
        guard let cgImage = image.cgImage else { throw ClassifierError.unreadableImage }
        if let url = Self.bundledModelURL {
            return try await Self.classifyWithCoreML(cgImage, modelURL: url, top: top)
        }
        let observations = try await ClassifyImageRequest().perform(on: cgImage, orientation: Self.orientation(image))
        return observations
            .filter { $0.confidence > 0.05 }
            .sorted { $0.confidence > $1.confidence }
            .prefix(top)
            .map { Classification(label: Self.readable($0.identifier), confidence: Double($0.confidence)) }
    }

    private static func classifyWithCoreML(_ image: CGImage, modelURL: URL, top: Int) async throws -> [Classification] {
        let model = try await MLModel.load(contentsOf: modelURL)
        var request = CoreMLRequest(model: try CoreMLModelContainer(model: model))
        request.cropAndScaleAction = .centerCrop
        let results = try await request.perform(on: image)
        return results
            .compactMap { $0 as? ClassificationObservation }
            .sorted { $0.confidence > $1.confidence }
            .prefix(top)
            .map { Classification(label: readable($0.identifier), confidence: Double($0.confidence)) }
    }

    private static func readable(_ identifier: String) -> String {
        identifier.replacingOccurrences(of: "_", with: " ").capitalized
    }

    private static func orientation(_ image: UIImage) -> CGImagePropertyOrientation {
        switch image.imageOrientation {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
