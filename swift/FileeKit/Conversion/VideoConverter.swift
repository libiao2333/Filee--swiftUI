import Foundation
import AVFoundation
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers

/// Video transcoding with AVAssetExportSession and animated GIF export with AVAssetImageGenerator.
public enum VideoConverter {
    public static func convert(
        input: URL,
        fileType: String,
        preset: String,
        to output: URL,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let asset = AVURLAsset(url: input)
        let presetName: String
        switch preset {
        case "720p": presetName = AVAssetExportPreset1280x720
        case "medium": presetName = AVAssetExportPresetMediumQuality
        default: presetName = AVAssetExportPresetHighestQuality
        }
        guard let session = AVAssetExportSession(asset: asset, presetName: presetName) else {
            throw ConversionError.conversionFailed("Cannot open video")
        }
        let avType: AVFileType
        switch fileType {
        case "mov": avType = .mov
        case "m4v": avType = .m4v
        default: avType = .mp4
        }
        guard session.supportedFileTypes.contains(avType) else {
            throw ConversionError.conversionFailed("This video cannot be written as \(fileType.uppercased())")
        }

        try? FileManager.default.removeItem(at: output)

        if #available(macOS 15.0, iOS 18.0, *) {
            let monitor = Task {
                while !Task.isCancelled {
                    progress(Double(session.progress))
                    try? await Task.sleep(nanoseconds: 120_000_000)
                }
            }
            defer { monitor.cancel() }
            do {
                try await session.export(to: output, as: avType)
                progress(1)
            } catch is CancellationError {
                throw ConversionError.cancelled
            } catch {
                throw error
            }
        } else {
            session.outputURL = output
            session.outputFileType = avType
            session.shouldOptimizeForNetworkUse = true
            let monitor = Task {
                while !Task.isCancelled {
                    progress(Double(session.progress))
                    try? await Task.sleep(nanoseconds: 120_000_000)
                }
            }
            defer { monitor.cancel() }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                session.exportAsynchronously { continuation.resume() }
            }
            switch session.status {
            case .completed:
                progress(1)
            case .cancelled:
                throw ConversionError.cancelled
            default:
                throw session.error ?? ConversionError.conversionFailed("Video export failed")
            }
        }
    }

    /// Animated GIF: 12 fps, capped at 480 px (like Filee's built-in GIF preset).
    public static func toGIF(
        input: URL,
        to output: URL,
        maxWidth: CGFloat = 480,
        fps: Double = 12,
        progress: @escaping @Sendable (Double) -> Void
    ) async throws {
        let asset = AVURLAsset(url: input)
        let duration = try await asset.load(.duration).seconds
        guard duration > 0.05 else {
            throw ConversionError.conversionFailed("Video is too short")
        }

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxWidth, height: maxWidth)
        generator.requestedTimeToleranceBefore = CMTime(value: 1, timescale: 60)
        generator.requestedTimeToleranceAfter = CMTime(value: 1, timescale: 60)

        let maxFrames = 600
        let naturalFrames = Int((duration * fps).rounded(.up))
        let frameCount = max(1, min(maxFrames, naturalFrames))
        let delay = duration / Double(frameCount)

        try? FileManager.default.removeItem(at: output)
        guard let destination = CGImageDestinationCreateWithURL(
            output as CFURL,
            UTType.gif.identifier as CFString,
            frameCount,
            nil
        ) else {
            throw ConversionError.conversionFailed("Cannot write GIF")
        }
        CGImageDestinationSetProperties(destination, [
            kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0],
        ] as CFDictionary)

        for index in 0..<frameCount {
            try Task.checkCancellation()
            let seconds = Double(index) * delay
            let time = CMTime(seconds: seconds, preferredTimescale: 600)
            let image: CGImage
            do {
                image = try await generator.image(at: time).image
            } catch {
                continue
            }
            let frameProperties: [CFString: Any] = [
                kCGImagePropertyGIFDictionary: [
                    kCGImagePropertyGIFDelayTime: delay,
                    kCGImagePropertyGIFUnclampedDelayTime: delay,
                ],
            ]
            CGImageDestinationAddImage(destination, image, frameProperties as CFDictionary)
            progress(Double(index + 1) / Double(frameCount))
        }
        guard CGImageDestinationFinalize(destination) else {
            throw ConversionError.conversionFailed("Could not finish GIF")
        }
        progress(1)
    }
}
