import Foundation

public enum RouteKind: Equatable, Sendable {
    case image(formatID: String)
    case pdfPages(imageFormatID: String)
    case imagesToPDF
    case pdfToText
    case textToPDF
    case textConvert(formatID: String)
    case audio(formatID: String, codec: String?)
    case video(fileType: String, preset: String)
    case videoToGIF
    case copy
    case mergePDF
}

public struct PlannedRoute: Equatable, Sendable {
    public let kind: RouteKind
    public let outputExtension: String
}

/// Decides how a single file reaches a preset's target with the built-in native engines.
public enum RoutePlanner {
    public static func plan(source: URL, preset: Preset) -> PlannedRoute? {
        guard let sourceFormat = FormatRegistry.detect(url: source) else { return nil }

        if preset.action == .mergePDF {
            guard canMakePDF(sourceFormat) else { return nil }
            return PlannedRoute(kind: .mergePDF, outputExtension: "pdf")
        }

        let target = preset.targetFormat

        // Same format as the source (resize / grayscale / compress).
        if target == Preset.sameAsSource {
            guard sourceFormat.category == .image else { return nil }
            return PlannedRoute(kind: .image(formatID: sourceFormat.id), outputExtension: sourceFormat.primaryExtension)
        }

        // Identity copy (e.g. PDF selected on a PDF donut's "to-pdf" slice).
        if target == sourceFormat.id {
            return PlannedRoute(kind: .copy, outputExtension: sourceFormat.primaryExtension)
        }

        guard let targetFormat = FormatRegistry.format(id: target), targetFormat.isWritable else { return nil }

        switch targetFormat.category {
        case .image:
            if targetFormat.id == "gif", sourceFormat.category == .video {
                return PlannedRoute(kind: .videoToGIF, outputExtension: "gif")
            }
            if sourceFormat.category == .image {
                return PlannedRoute(kind: .image(formatID: targetFormat.id), outputExtension: targetFormat.primaryExtension)
            }
            if sourceFormat.category == .pdf {
                return PlannedRoute(kind: .pdfPages(imageFormatID: targetFormat.id), outputExtension: targetFormat.primaryExtension)
            }
            return nil

        case .pdf:
            switch sourceFormat.category {
            case .image:
                return PlannedRoute(kind: .imagesToPDF, outputExtension: "pdf")
            case .text:
                return PlannedRoute(kind: .textToPDF, outputExtension: "pdf")
            case .pdf:
                return PlannedRoute(kind: .copy, outputExtension: "pdf")
            default:
                return nil
            }

        case .audio:
            if sourceFormat.category == .audio || sourceFormat.category == .video {
                let codec = targetFormat.id == "m4a" ? (preset.audioCodec ?? "aac") : nil
                return PlannedRoute(kind: .audio(formatID: targetFormat.id, codec: codec), outputExtension: targetFormat.primaryExtension)
            }
            return nil

        case .video:
            guard sourceFormat.category == .video else { return nil }
            return PlannedRoute(
                kind: .video(fileType: targetFormat.id, preset: preset.videoPreset ?? "highest"),
                outputExtension: targetFormat.primaryExtension
            )

        case .text:
            switch sourceFormat.category {
            case .text:
                return PlannedRoute(kind: .textConvert(formatID: targetFormat.id), outputExtension: targetFormat.primaryExtension)
            case .pdf:
                guard targetFormat.id == "txt" else { return nil }
                return PlannedRoute(kind: .pdfToText, outputExtension: "txt")
            default:
                return nil
            }
        }
    }

    /// Whether a source can be turned into a PDF page (for Merge PDF and the PDF target).
    public static func canMakePDF(_ format: FileFormat) -> Bool {
        switch format.category {
        case .pdf, .image, .text: return true
        default: return false
        }
    }

    public static func canMakePDF(url: URL) -> Bool {
        guard let format = FormatRegistry.detect(url: url) else { return false }
        return canMakePDF(format)
    }
}

public struct PresetAvailability: Equatable, Sendable {
    public let routableCount: Int
    public let totalCount: Int

    public init(routableCount: Int, totalCount: Int) {
        self.routableCount = routableCount
        self.totalCount = totalCount
    }

    public var isAvailable: Bool {
        guard totalCount > 0 else { return false }
        return routableCount > 0
    }

    public var isPartial: Bool {
        routableCount > 0 && routableCount < totalCount
    }
}

public enum AvailabilityChecker {
    public static func availability(preset: Preset, files: [URL]) -> PresetAvailability {
        guard !files.isEmpty else { return PresetAvailability(routableCount: 0, totalCount: 0) }
        let routable = files.filter { RoutePlanner.plan(source: $0, preset: preset) != nil }.count
        if preset.action == .mergePDF {
            // A merge needs at least two documents.
            return PresetAvailability(routableCount: routable >= 2 ? routable : 0, totalCount: files.count)
        }
        return PresetAvailability(routableCount: routable, totalCount: files.count)
    }

    public static func isAvailable(preset: Preset, files: [URL]) -> Bool {
        availability(preset: preset, files: files).isAvailable
    }
}
