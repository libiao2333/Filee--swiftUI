import Foundation
import Observation

public struct HistoryEntry: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var date: Date
    public var presetID: String
    public var presetName: String
    public var targetExt: String
    public var sourceNames: [String]
    /// Absolute output paths.
    public var outputs: [String]
    /// Output paths relative to the Documents folder (iOS: container paths change between installs).
    public var relativeOutputs: [String]?
    public var skippedCount: Int
    public var success: Bool
    public var message: String?

    public init(
        id: UUID = UUID(),
        date: Date = Date(),
        presetID: String,
        presetName: String,
        targetExt: String,
        sourceNames: [String],
        outputs: [String],
        relativeOutputs: [String]? = nil,
        skippedCount: Int = 0,
        success: Bool = true,
        message: String? = nil
    ) {
        self.id = id
        self.date = date
        self.presetID = presetID
        self.presetName = presetName
        self.targetExt = targetExt
        self.sourceNames = sourceNames
        self.outputs = outputs
        self.relativeOutputs = relativeOutputs
        self.skippedCount = skippedCount
        self.success = success
        self.message = message
    }
}

@MainActor
@Observable
public final class HistoryStore {
    public private(set) var entries: [HistoryEntry] = []
    private let fileURL: URL
    private let limit = 200

    public init(directory: URL = FileePaths.appSupportDirectory) {
        self.fileURL = directory.appendingPathComponent("history.json")
        load()
    }

    public func add(_ entry: HistoryEntry) {
        entries.insert(entry, at: 0)
        if entries.count > limit { entries.removeLast(entries.count - limit) }
        save()
    }

    public func remove(id: UUID) {
        entries.removeAll { $0.id == id }
        save()
    }

    public func clear() {
        entries.removeAll()
        save()
    }

    public func resolvedOutputs(for entry: HistoryEntry) -> [URL] {
        var result: [URL] = []
        let docs = FileePaths.documentsDirectory
        for (index, path) in entry.outputs.enumerated() {
            let absolute = URL(fileURLWithPath: path)
            if FileManager.default.fileExists(atPath: absolute.path) {
                result.append(absolute)
            } else if let rel = entry.relativeOutputs, index < rel.count {
                let candidate = docs.appendingPathComponent(rel[index])
                if FileManager.default.fileExists(atPath: candidate.path) {
                    result.append(candidate)
                }
            }
        }
        return result
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([HistoryEntry].self, from: data) {
            entries = decoded
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(entries) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
