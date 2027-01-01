import Foundation
import ImageIO
import CoreGraphics
import CoreImage
import UniformTypeIdentifiers

/// Raster image conversions on top of ImageIO / CoreGraphics / CoreImage.
public enum ImageConverter {
    private static let ciContext = CIContext(options: [.cacheIntermediates: false])

    public static func loadCGImage(from url: URL) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            throw ConversionError.unreadableFile(url.lastPathComponent)
        }
        let options: [CFString: Any] = [
            kCGImageSourceShouldCache: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, options as CFDictionary) else {
            throw ConversionError.unreadableFile(url.lastPathComponent)
        }
        return image
    }

    public static func convert(
        input: URL,
        targetFormatID: String,
        quality: Double?,
        resizePercent: Double?,
        grayscale: Bool,
        to output: URL
    ) throws {
        var image = try loadCGImage(from: input)

        if let percent = resizePercent, percent > 0, abs(percent - 100) > 0.01 {
            image = try resized(image, percent: percent)
        }
        if grayscale {
            image = grayscaleImage(image)
        }
        if targetFormatID == "ico" {
            image = try squareIcon(image, side: 256)
        }
        try write(image, to: output, formatID: targetFormatID, quality: quality)
    }

    public static func write(_ image: CGImage, to url: URL, formatID: String, quality: Double?) throws {
        let typeIdentifier: String
        if let format = FormatRegistry.format(id: formatID), let ut = format.utType {
            typeIdentifier = ut.identifier
        } else {
            typeIdentifier = UTType.png.identifier
        }

        try? FileManager.default.removeItem(at: url)
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, typeIdentifier as CFString, 1, nil) else {
            throw ConversionError.conversionFailed("Cannot write \(formatID) files")
        }

        var properties: [CFString: Any] = [:]
        if let quality {
            properties[kCGImageDestinationLossyCompressionQuality] = min(max(quality, 0), 1)
        }
        if formatID == "gif" {
            properties[kCGImagePropertyGIFDictionary] = [kCGImagePropertyGIFLoopCount: 0]
        }
        if formatID == "tiff" {
            properties[kCGImagePropertyTIFFDictionary] = [kCGImagePropertyTIFFCompression: 5] // LZW
        }

        CGImageDestinationAddImage(destination, image, properties.isEmpty ? nil : properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw ConversionError.conversionFailed("Could not finish writing \(url.lastPathComponent)")
        }
    }

    // MARK: - Transforms

    private static func resized(_ image: CGImage, percent: Double) throws -> CGImage {
        let width = max(1, Int((Double(image.width) * percent / 100).rounded()))
        let height = max(1, Int((Double(image.height) * percent / 100).rounded()))
        return try render(width: width, height: height) { ctx in
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
    }

    /// ICO files need a square canvas: fit the picture inside a transparent square.
    private static func squareIcon(_ image: CGImage, side: Int) throws -> CGImage {
        try render(width: side, height: side) { ctx in
            ctx.interpolationQuality = .high
            let scale = min(Double(side) / Double(image.width), Double(side) / Double(image.height))
            let width = Double(image.width) * scale
            let height = Double(image.height) * scale
            let rect = CGRect(x: (Double(side) - width) / 2, y: (Double(side) - height) / 2, width: width, height: height)
            ctx.draw(image, in: rect)
        }
    }

    private static func render(width: Int, height: Int, draw: (CGContext) -> Void) throws -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ConversionError.conversionFailed("Out of memory while resizing")
        }
        draw(ctx)
        guard let result = ctx.makeImage() else {
            throw ConversionError.conversionFailed("Could not render resized image")
        }
        return result
    }

    private static func grayscaleImage(_ image: CGImage) -> CGImage {
        let ciImage = CIImage(cgImage: image)
        guard let filter = CIFilter(name: "CIColorControls") else { return image }
        filter.setValue(ciImage, forKey: kCIInputImageKey)
        filter.setValue(0.0, forKey: kCIInputSaturationKey)
        guard let output = filter.outputImage,
              let cg = ciContext.createCGImage(output, from: ciImage.extent) else {
            return image
        }
        return cg
    }

    // MARK: - Thumbnails

    public static func makeThumbnail(url: URL, maxPixel: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    public static func dimensions(of url: URL) -> CGSize? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Double,
              let h = props[kCGImagePropertyPixelHeight] as? Double else {
            return nil
        }
        return CGSize(width: w, height: h)
    }
}
