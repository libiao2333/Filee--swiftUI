import Foundation

public enum AppearanceMode: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark
}

public enum TriggerModifier: String, Codable, CaseIterable, Sendable {
    case option
    case control
    case command

    public var symbol: String {
        switch self {
        case .option: return "⌥"
        case .control: return "⌃"
        case .command: return "⌘"
        }
    }

    public var keyName: String {
        switch self {
        case .option: return "Option"
        case .control: return "Control"
        case .command: return "Command"
        }
    }
}

public enum OutputLocation: String, Codable, CaseIterable, Sendable {
    case sameFolder
    case subfolder
    case customFolder
}

public enum ConflictPolicy: String, Codable, CaseIterable, Sendable {
    case rename
    case overwrite
    case skip
}

/// User preferences persisted to `settings.json`.
public struct AppSettings: Codable, Equatable, Sendable {
    public var appearance: AppearanceMode = .system
    public var accentHex: String = "#7F77DD"

    // Donut look & feel
    public var donutRadius: Double = 150
    public var holeRatio: Double = 0.42
    public var donutOpacity: Double = 0.96
    public var showCaptions: Bool = true
    public var progressRingSeconds: Int = 5

    // Gestures
    public var gesturesEnabled: Bool = true
    public var triggerModifier: TriggerModifier = .option
    public var allowLateModifier: Bool = true
    public var flipWithTab: Bool = true
    public var flipWithWheel: Bool = true

    // Output
    public var outputLocation: OutputLocation = .sameFolder
    public var subfolderName: String = "Converted"
    public var customFolderPath: String?
    public var fileNamePattern: String = "{name}"
    public var conflictPolicy: ConflictPolicy = .rename
    public var openAfterConvert: Bool = false

    public var reduceMotion: Bool = false

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        appearance = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearance) ?? .system
        accentHex = try c.decodeIfPresent(String.self, forKey: .accentHex) ?? "#7F77DD"
        donutRadius = try c.decodeIfPresent(Double.self, forKey: .donutRadius) ?? 150
        holeRatio = try c.decodeIfPresent(Double.self, forKey: .holeRatio) ?? 0.42
        donutOpacity = try c.decodeIfPresent(Double.self, forKey: .donutOpacity) ?? 0.96
        showCaptions = try c.decodeIfPresent(Bool.self, forKey: .showCaptions) ?? true
        progressRingSeconds = try c.decodeIfPresent(Int.self, forKey: .progressRingSeconds) ?? 5
        gesturesEnabled = try c.decodeIfPresent(Bool.self, forKey: .gesturesEnabled) ?? true
        triggerModifier = try c.decodeIfPresent(TriggerModifier.self, forKey: .triggerModifier) ?? .option
        allowLateModifier = try c.decodeIfPresent(Bool.self, forKey: .allowLateModifier) ?? true
        flipWithTab = try c.decodeIfPresent(Bool.self, forKey: .flipWithTab) ?? true
        flipWithWheel = try c.decodeIfPresent(Bool.self, forKey: .flipWithWheel) ?? true
        outputLocation = try c.decodeIfPresent(OutputLocation.self, forKey: .outputLocation) ?? .sameFolder
        subfolderName = try c.decodeIfPresent(String.self, forKey: .subfolderName) ?? "Converted"
        customFolderPath = try c.decodeIfPresent(String.self, forKey: .customFolderPath)
        fileNamePattern = try c.decodeIfPresent(String.self, forKey: .fileNamePattern) ?? "{name}"
        conflictPolicy = try c.decodeIfPresent(ConflictPolicy.self, forKey: .conflictPolicy) ?? .rename
        openAfterConvert = try c.decodeIfPresent(Bool.self, forKey: .openAfterConvert) ?? false
        reduceMotion = try c.decodeIfPresent(Bool.self, forKey: .reduceMotion) ?? false
    }
}

/// Curated accent colours offered in Settings → Theme.
public struct AccentChoice: Identifiable, Hashable, Sendable {
    public let id: String
    public let nameKey: String
    public let hex: String
    public let darkHex: String

    public init(id: String, nameKey: String, hex: String, darkHex: String) {
        self.id = id
        self.nameKey = nameKey
        self.hex = hex
        self.darkHex = darkHex
    }
}

public enum AccentPalette {
    public static let choices: [AccentChoice] = [
        AccentChoice(id: "violet", nameKey: "accent.violet", hex: "#7F77DD", darkHex: "#9A93F0"),
        AccentChoice(id: "indigo", nameKey: "accent.indigo", hex: "#4F6EF7", darkHex: "#7C93FF"),
        AccentChoice(id: "mint", nameKey: "accent.mint", hex: "#1D9E75", darkHex: "#3CC79A"),
        AccentChoice(id: "peach", nameKey: "accent.peach", hex: "#F08A6C", darkHex: "#FF9F82"),
        AccentChoice(id: "rose", nameKey: "accent.rose", hex: "#E0568A", darkHex: "#F47BA8"),
        AccentChoice(id: "amber", nameKey: "accent.amber", hex: "#E8A33D", darkHex: "#F4BA60"),
        AccentChoice(id: "ocean", nameKey: "accent.ocean", hex: "#2B9FD8", darkHex: "#5CC1F0"),
        AccentChoice(id: "graphite", nameKey: "accent.graphite", hex: "#6B7280", darkHex: "#9AA3B2"),
    ]
}
