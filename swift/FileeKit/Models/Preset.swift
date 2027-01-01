import Foundation

public enum PresetAction: String, Codable, Sendable {
    /// Ordinary per-file conversion.
    case convert
    /// Convert every input to PDF (when needed) and merge them into one document.
    case mergePDF
}

/// A named conversion recipe. The donut shows presets; dropping files on one runs it.
public struct Preset: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    /// Literal display name (used when `nameKey` is nil, or for user presets).
    public var name: String
    /// Localization key for built-in presets whose name changes with the language.
    public var nameKey: String?
    /// Target format id, or `*` for "same format as the source".
    public var targetFormat: String
    public var action: PresetAction
    /// Lossy compression quality, 0...1 (JPG, HEIC, AVIF, compressed images).
    public var quality: Double?
    /// Resize to this percentage of the source dimensions (50 = half size).
    public var resizePercent: Double?
    public var grayscale: Bool
    /// Keep the result only when it is smaller than the source; otherwise skip it.
    public var onlyIfSmaller: Bool
    /// Audio codec override inside the M4A container: "aac" or "alac".
    public var audioCodec: String?
    /// Export preset for video targets: "highest", "720p", "medium".
    public var videoPreset: String?
    /// File name pattern; `{name}` is replaced by the source file's stem.
    public var outputPattern: String
    /// SF Symbol shown on the donut slice.
    public var icon: String
    public var isBuiltIn: Bool
    /// Shows the "Same format" caption under the slice name.
    public var captionSameFormat: Bool
    /// Optional literal caption (e.g. "PDF" under Merge PDF).
    public var caption: String?

    public static let sameAsSource = "*"

    public init(
        id: String,
        name: String,
        nameKey: String? = nil,
        targetFormat: String,
        action: PresetAction = .convert,
        quality: Double? = nil,
        resizePercent: Double? = nil,
        grayscale: Bool = false,
        onlyIfSmaller: Bool = false,
        audioCodec: String? = nil,
        videoPreset: String? = nil,
        outputPattern: String = "{name}",
        icon: String = "arrow.right.doc.on.clipboard",
        isBuiltIn: Bool = true,
        captionSameFormat: Bool = false,
        caption: String? = nil
    ) {
        self.id = id
        self.name = name
        self.nameKey = nameKey
        self.targetFormat = targetFormat
        self.action = action
        self.quality = quality
        self.resizePercent = resizePercent
        self.grayscale = grayscale
        self.onlyIfSmaller = onlyIfSmaller
        self.audioCodec = audioCodec
        self.videoPreset = videoPreset
        self.outputPattern = outputPattern
        self.icon = icon
        self.isBuiltIn = isBuiltIn
        self.captionSameFormat = captionSameFormat
        self.caption = caption
    }

    /// Extension the preset produces for a given source file.
    public func outputExtension(sourceExtension: String) -> String {
        if targetFormat == Preset.sameAsSource {
            return sourceExtension.lowercased()
        }
        return FormatRegistry.format(id: targetFormat)?.primaryExtension ?? targetFormat
    }

    public var isSameAsSource: Bool { targetFormat == Preset.sameAsSource }

    /// Whether the preset accepts lossy quality / image options.
    public var supportsQuality: Bool {
        switch targetFormat {
        case "jpg", "heic", "avif", Preset.sameAsSource: return true
        default: return false
        }
    }
}
