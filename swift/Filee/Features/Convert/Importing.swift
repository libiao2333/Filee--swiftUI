#if os(iOS)
import Foundation
import SwiftUI
import Photos
import PhotosUI
import UniformTypeIdentifiers
import FileeKit

/// Copies picked files into the app's sandbox inbox so conversions never touch security-scoped URLs.
@MainActor
enum ImportHelper {
    static func copyToInbox(_ urls: [URL]) -> [URL] {
        let batch = FileePaths.inboxDirectory.appendingPathComponent(String(UUID().uuidString.prefix(8)), isDirectory: true)
        try? FileManager.default.createDirectory(at: batch, withIntermediateDirectories: true)
        var results: [URL] = []
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let name = url.lastPathComponent.isEmpty ? "file" : url.lastPathComponent
            let destination = uniqueURL(in: batch, name: name)
            do {
                try FileManager.default.copyItem(at: url, to: destination)
                results.append(destination)
            } catch {
                continue
            }
        }
        return results
    }

    static func importPhotos(_ items: [PhotosPickerItem]) async -> [URL] {
        let batch = FileePaths.inboxDirectory.appendingPathComponent(String(UUID().uuidString.prefix(8)), isDirectory: true)
        try? FileManager.default.createDirectory(at: batch, withIntermediateDirectories: true)
        var results: [URL] = []
        for (index, item) in items.enumerated() {
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
            let destination = uniqueURL(in: batch, name: "Photo-\(index + 1).\(ext)")
            if (try? data.write(to: destination, options: .atomic)) != nil {
                results.append(destination)
            }
        }
        return results
    }

    private static func uniqueURL(in directory: URL, name: String) -> URL {
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var candidate = directory.appendingPathComponent(name)
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(base) \(counter).\(ext)")
            counter += 1
        }
        return candidate
    }
}

/// Saves converted images / videos into the system photo library.
enum PhotoSaver {
    static func canSave(_ url: URL) -> Bool {
        guard let format = FormatRegistry.detect(url: url) else { return false }
        return format.category == .image || format.category == .video
    }

    static func save(_ url: URL) async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        guard let format = FormatRegistry.detect(url: url) else { return false }
        let resourceType: PHAssetResourceType = format.category == .video ? .video : .photo
        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.shouldMoveFile = false
                request.addResource(with: resourceType, fileURL: url, options: options)
            }
            return true
        } catch {
            return false
        }
    }
}
#endif
