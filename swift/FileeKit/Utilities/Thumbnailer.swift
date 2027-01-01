import Foundation
import ImageIO
import PDFKit
import AVFoundation
import CoreGraphics

/// Generates small preview images for history rows and file cards.
public enum Thumbnailer {
    private static let cache = NSCache<NSString, PlatformImage>()

    public static func thumbnail(for url: URL, maxPixel: Int = 160) async -> PlatformImage? {
        let key = "\(url.path)#\(maxPixel)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let image = await generate(url: url, maxPixel: maxPixel)
        if let image {
            cache.setObject(image, forKey: key)
        }
        return image
    }

    private static func generate(url: URL, maxPixel: Int) async -> PlatformImage? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard let format = FormatRegistry.detect(url: url) else { return nil }

        switch format.category {
        case .image:
            if let cg = ImageConverter.makeThumbnail(url: url, maxPixel: maxPixel) {
                return PlatformImage.from(cgImage: cg)
            }
            return nil

        case .pdf:
            guard let document = PDFDocument(url: url), let page = document.page(at: 0) else { return nil }
            return page.thumbnail(of: CGSize(width: maxPixel, height: maxPixel), for: .mediaBox)

        case .video:
            let asset = AVURLAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: maxPixel, height: maxPixel)
            if let cg = try? await generator.image(at: CMTime(seconds: 0.2, preferredTimescale: 600)).image {
                return PlatformImage.from(cgImage: cg)
            }
            return nil

        case .audio:
            let asset = AVURLAsset(url: url)
            if let metadata = try? await asset.load(.commonMetadata) {
                for item in metadata where item.commonKey == .commonKeyArtwork {
                    if let data = try? await item.load(.dataValue), let image = PlatformImage(data: data) {
                        return image
                    }
                }
            }
            return nil

        case .text:
            return nil
        }
    }
}
