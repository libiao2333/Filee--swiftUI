import Foundation

public enum DonutFace: String, Codable, CaseIterable, Sendable {
    case front
    case back
}

/// A donut layout for one family of source files (e.g. "Images" for jpg/png/...).
public struct ToolbarProfile: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var nameKey: String?
    public var category: FormatCategory
    /// Source extensions (without dot) that select this profile.
    public var extensions: [String]
    /// Preset ids on the front face, clockwise from 12 o'clock.
    public var front: [String]
    /// Preset ids on the back face (Tab / mouse wheel flips the open donut).
    public var back: [String]
    /// Catch-all profile used for mixed selections no other profile covers.
    public var isFallback: Bool
    public var icon: String

    public init(
        id: String,
        name: String,
        nameKey: String? = nil,
        category: FormatCategory,
        extensions: [String],
        front: [String],
        back: [String],
        isFallback: Bool = false,
        icon: String = "circle.hexagongrid"
    ) {
        self.id = id
        self.name = name
        self.nameKey = nameKey
        self.category = category
        self.extensions = extensions
        self.front = front
        self.back = back
        self.isFallback = isFallback
        self.icon = icon
    }

    public func matches(extension ext: String) -> Bool {
        let clean = ext.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return extensions.contains(clean)
    }

    public func presetIDs(for face: DonutFace) -> [String] {
        face == .front ? front : back
    }
}

public enum ProfileSelector {
    /// Picks the profile for a set of files: the first normal profile that covers every
    /// file's extension, otherwise the mixed-files catch-all.
    public static func select(profiles: [ToolbarProfile], files: [URL]) -> ToolbarProfile? {
        let extensions = Set(files.map { $0.pathExtension.lowercased() }).filter { !$0.isEmpty }
        if !extensions.isEmpty {
            for profile in profiles where !profile.isFallback {
                if extensions.allSatisfy({ profile.matches(extension: $0) }) {
                    return profile
                }
            }
        }
        return profiles.first(where: { $0.isFallback }) ?? profiles.first
    }
}
