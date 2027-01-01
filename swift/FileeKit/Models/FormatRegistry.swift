import Foundation
import UniformTypeIdentifiers

/// Broad family a format belongs to. Drives profile selection and which engines can run.
public enum FormatCategory: String, Codable, CaseIterable, Sendable {
    case image
    case pdf
    case audio
    case video
    case text

    public var localizationKey: String { "category.\(rawValue)" }
}

/// One file format Filee knows about.
public struct FileFormat: Identifiable, Hashable, Sendable {
    public let id: String
    public let displayName: String
    public let category: FormatCategory
    public let extensions: [String]
    public let isWritable: Bool
    /// SF Symbol used for slice / list icons.
    public let icon: String

    public init(id: String, displayName: String, category: FormatCategory, extensions: [String], isWritable: Bool, icon: String) {
        self.id = id
        self.displayName = displayName
        self.category = category
        self.extensions = extensions
        self.isWritable = isWritable
        self.icon = icon
    }

    public var primaryExtension: String { extensions.first ?? id }

    public var utType: UTType? {
        UTType(filenameExtension: primaryExtension)
    }
}

/// Lookup table of every format this SwiftUI build can convert.
public enum FormatRegistry {
    public static let known: [FileFormat] = [
        // Images
        FileFormat(id: "png", displayName: "PNG", category: .image, extensions: ["png"], isWritable: true, icon: "photo"),
        FileFormat(id: "jpg", displayName: "JPG", category: .image, extensions: ["jpg", "jpeg", "jpe"], isWritable: true, icon: "photo.fill"),
        FileFormat(id: "heic", displayName: "HEIC", category: .image, extensions: ["heic", "heif"], isWritable: true, icon: "photo.stack"),
        FileFormat(id: "avif", displayName: "AVIF", category: .image, extensions: ["avif"], isWritable: true, icon: "photo.stack"),
        FileFormat(id: "tiff", displayName: "TIFF", category: .image, extensions: ["tiff", "tif"], isWritable: true, icon: "doc.richtext"),
        FileFormat(id: "bmp", displayName: "BMP", category: .image, extensions: ["bmp"], isWritable: true, icon: "photo.artframe"),
        FileFormat(id: "gif", displayName: "GIF", category: .image, extensions: ["gif"], isWritable: true, icon: "rectangle.stack.badge.play"),
        FileFormat(id: "ico", displayName: "ICO", category: .image, extensions: ["ico"], isWritable: true, icon: "app.badge"),
        FileFormat(id: "webp", displayName: "WEBP", category: .image, extensions: ["webp"], isWritable: false, icon: "photo.on.rectangle"),

        // PDF
        FileFormat(id: "pdf", displayName: "PDF", category: .pdf, extensions: ["pdf"], isWritable: true, icon: "doc.richtext.fill"),

        // Audio
        FileFormat(id: "m4a", displayName: "M4A", category: .audio, extensions: ["m4a"], isWritable: true, icon: "music.note"),
        FileFormat(id: "wav", displayName: "WAV", category: .audio, extensions: ["wav", "wave"], isWritable: true, icon: "waveform"),
        FileFormat(id: "aiff", displayName: "AIFF", category: .audio, extensions: ["aiff", "aif"], isWritable: true, icon: "waveform.circle"),
        FileFormat(id: "mp3", displayName: "MP3", category: .audio, extensions: ["mp3"], isWritable: false, icon: "music.note"),
        FileFormat(id: "aac", displayName: "AAC", category: .audio, extensions: ["aac"], isWritable: false, icon: "music.note"),
        FileFormat(id: "flac", displayName: "FLAC", category: .audio, extensions: ["flac"], isWritable: false, icon: "music.note"),

        // Video
        FileFormat(id: "mp4", displayName: "MP4", category: .video, extensions: ["mp4"], isWritable: true, icon: "film"),
        FileFormat(id: "mov", displayName: "MOV", category: .video, extensions: ["mov"], isWritable: true, icon: "video"),
        FileFormat(id: "m4v", displayName: "M4V", category: .video, extensions: ["m4v"], isWritable: true, icon: "video"),

        // Text
        FileFormat(id: "txt", displayName: "TXT", category: .text, extensions: ["txt"], isWritable: true, icon: "doc.plaintext"),
        FileFormat(id: "md", displayName: "Markdown", category: .text, extensions: ["md", "markdown"], isWritable: true, icon: "text.alignleft"),
        FileFormat(id: "html", displayName: "HTML", category: .text, extensions: ["html", "htm"], isWritable: true, icon: "chevron.left.forwardslash.chevron.right"),
        FileFormat(id: "rtf", displayName: "RTF", category: .text, extensions: ["rtf"], isWritable: true, icon: "doc.text"),
    ]

    private static let byID: [String: FileFormat] = Dictionary(uniqueKeysWithValues: known.map { ($0.id, $0) })
    private static let byExtension: [String: FileFormat] = {
        var map: [String: FileFormat] = [:]
        for format in known {
            for ext in format.extensions { map[ext] = format }
        }
        return map
    }()

    public static func format(id: String) -> FileFormat? { byID[id] }

    public static func format(forExtension ext: String) -> FileFormat? {
        byExtension[ext.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))]
    }

    public static func detect(url: URL) -> FileFormat? {
        format(forExtension: url.pathExtension)
    }

    public static func formats(in category: FormatCategory) -> [FileFormat] {
        known.filter { $0.category == category }
    }

    public static func writableFormats(in category: FormatCategory) -> [FileFormat] {
        known.filter { $0.category == category && $0.isWritable }
    }

    public static let maxSlicesPerFace = 12
}
