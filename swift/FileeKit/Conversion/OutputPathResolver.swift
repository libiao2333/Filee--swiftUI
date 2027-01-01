import Foundation

/// Decides where a conversion writes its files and resolves name conflicts.
public enum OutputPathResolver {
    private static let fm = FileManager.default

    public static func outputDirectory(for input: URL, settings: AppSettings) -> URL {
        #if os(iOS)
        return FileePaths.convertedFolder
        #else
        let sourceDir = input.deletingLastPathComponent()
        switch settings.outputLocation {
        case .sameFolder:
            return sourceDir
        case .subfolder:
            let name = settings.subfolderName.trimmingCharacters(in: .whitespacesAndNewlines)
            let dir = sourceDir.appendingPathComponent(name.isEmpty ? "Converted" : name, isDirectory: true)
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            return dir
        case .customFolder:
            if let path = settings.customFolderPath, !path.isEmpty {
                let dir = URL(fileURLWithPath: path, isDirectory: true)
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                return dir
            }
            return sourceDir
        }
        #endif
    }

    /// Applies the `{name}` file-name pattern to a source file's stem.
    public static func baseName(for input: URL, pattern: String) -> String {
        let stem = input.deletingPathExtension().lastPathComponent
        let trimmed = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        let effective = trimmed.isEmpty ? "{name}" : trimmed
        let replaced = effective.replacingOccurrences(of: "{name}", with: stem)
        let cleaned = replaced.replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: ":", with: "_")
        return cleaned.isEmpty ? stem : cleaned
    }

    /// Resolves the final output URL, honouring the conflict policy and never overwriting the source.
    public static func resolve(
        directory: URL,
        baseName: String,
        fileExtension: String,
        source: URL?,
        settings: AppSettings,
        reserved: inout Set<String>
    ) -> URL? {
        let ext = fileExtension.lowercased()
        let sourcePath = source?.standardizedFileURL.path

        func candidate(_ index: Int) -> URL {
            let name = index <= 1 ? baseName : "\(baseName) (\(index))"
            return directory.appendingPathComponent("\(name).\(ext)")
        }

        switch settings.conflictPolicy {
        case .skip:
            let url = candidate(1)
            let path = url.standardizedFileURL.path
            if fm.fileExists(atPath: path) || reserved.contains(path) || path == sourcePath {
                return nil
            }
            reserved.insert(path)
            return url

        case .overwrite:
            let url = candidate(1)
            let path = url.standardizedFileURL.path
            if path == sourcePath {
                // Never overwrite the source file: fall back to renaming.
                return renamed(candidate: candidate, sourcePath: sourcePath, reserved: &reserved)
            }
            reserved.insert(path)
            return url

        case .rename:
            return renamed(candidate: candidate, sourcePath: sourcePath, reserved: &reserved)
        }
    }

    private static func renamed(
        candidate: (Int) -> URL,
        sourcePath: String?,
        reserved: inout Set<String>
    ) -> URL {
        var index = 1
        while index < 10_000 {
            let url = candidate(index)
            let path = url.standardizedFileURL.path
            if !fm.fileExists(atPath: path) && !reserved.contains(path) && path != sourcePath {
                reserved.insert(path)
                return url
            }
            index += 1
        }
        return candidate(Int(Date().timeIntervalSince1970))
    }
}
