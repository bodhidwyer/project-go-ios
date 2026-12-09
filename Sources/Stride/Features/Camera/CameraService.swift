@preconcurrency import AVFoundation
import Foundation
import Observation
import Photos
import UIKit

enum CameraError: LocalizedError {
    case noCamera, notAuthorized, captureFailed, photosNotAuthorized

    var errorDescription: String? {
        switch self {
        case .noCamera: "This device has no camera."
        case .notAuthorized: "Camera access is off. Turn it on in Settings > Stride."
        case .captureFailed: "The photo couldn't be taken."
        case .photosNotAuthorized: "Stride can't save to Photos. Allow it in Settings > Stride > Photos."
        }
    }
}

/// Takes photos with AVFoundation and saves them to Photos.
@MainActor
protocol CameraServicing: AnyObject {
    var session: AVCaptureSession { get }
    var isAuthorized: Bool { get }
    var lastPhoto: UIImage? { get }
    func prepare() async throws
    func stop()
    func capture() async throws -> Data
    func saveToPhotos(_ data: Data) async throws
}

@MainActor
@Observable
final class CameraService: CameraServicing {
    @ObservationIgnored let session = AVCaptureSession()
    private(set) var isAuthorized = false
    private(set) var lastPhoto: UIImage?

    @ObservationIgnored private let output = AVCapturePhotoOutput()
    @ObservationIgnored private let queue = DispatchQueue(label: "dev.projectgo.stride.camera")
    @ObservationIgnored private var configured = false
    @ObservationIgnored private var inFlight: PhotoCaptureDelegate?

    func prepare() async throws {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: isAuthorized = true
        case .notDetermined: isAuthorized = await AVCaptureDevice.requestAccess(for: .video)
        default: isAuthorized = false
        }
        guard isAuthorized else { throw CameraError.notAuthorized }
        if !configured {
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device) else { throw CameraError.noCamera }
            session.beginConfiguration()
            session.sessionPreset = .photo
            if session.canAddInput(input) { session.addInput(input) }
            if session.canAddOutput(output) { session.addOutput(output) }
            session.commitConfiguration()
            configured = true
        }
        let session = session
        queue.async { if !session.isRunning { session.startRunning() } }
    }

    func stop() {
        let session = session
        queue.async { if session.isRunning { session.stopRunning() } }
    }

    func capture() async throws -> Data {
        let data: Data = try await withCheckedThrowingContinuation { continuation in
            let delegate = PhotoCaptureDelegate { result in
                continuation.resume(with: result)
            }
            inFlight = delegate
            output.capturePhoto(with: AVCapturePhotoSettings(), delegate: delegate)
        }
        inFlight = nil
        lastPhoto = UIImage(data: data)
        return data
    }

    func saveToPhotos(_ data: Data) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw CameraError.photosNotAuthorized }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, data: data, options: nil)
        }
    }
}

/// AVFoundation calls this on its own queue; it only passes the photo's
/// bytes (Sendable) back.
private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate, @unchecked Sendable {
    private let completion: @Sendable (Result<Data, Error>) -> Void

    init(completion: @escaping @Sendable (Result<Data, Error>) -> Void) {
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error {
            completion(.failure(error))
        } else if let data = photo.fileDataRepresentation() {
            completion(.success(data))
        } else {
            completion(.failure(CameraError.captureFailed))
        }
    }
}
