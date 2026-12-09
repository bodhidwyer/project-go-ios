import Foundation
import Observation
import Photos
import PhotosUI
import SwiftUI
import UIKit

/// Photo Library access: permission, and turning picked items into images.
@MainActor
protocol PhotoLibraryServicing: AnyObject {
    var authorization: PHAuthorizationStatus { get }
    func requestAccess() async
    func loadImage(from item: PhotosPickerItem) async -> UIImage?
}

@MainActor
@Observable
final class PhotoLibraryService: PhotoLibraryServicing {
    private(set) var authorization = PHPhotoLibrary.authorizationStatus(for: .readWrite)

    /// The picker itself needs no permission; this is for browsing the
    /// whole library and for saving.
    func requestAccess() async {
        authorization = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    func loadImage(from item: PhotosPickerItem) async -> UIImage? {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
    }
}
