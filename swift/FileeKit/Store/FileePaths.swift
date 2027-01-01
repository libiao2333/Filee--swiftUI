import Foundation

/// Well-known locations Filee reads and writes.
public enum FileePaths {
    private static let fm = FileManager.default

    /// `~/Library/Application Support/Filee` (macOS) / `Library/Application Support/Filee` (iOS).
    public static var appSupportDirectory: URL {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.temporaryDirectory
        let dir = base.appendingPathComponent("Filee", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// The app's Documents folder (iOS: visible in Files; macOS: user's Documents).
    public static var documentsDirectory: URL {
        if let url = fm.urls(for: .documentDirectory, in: .userDomainMask).first {
            return url
        }
        return fm.temporaryDirectory
    }

    /// iOS output folder inside Documents (visible in the Files app as "Filee/Converted").
    public static var convertedFolder: URL {
        let dir = documentsDirectory.appendingPathComponent("Converted", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Scratch folder for imported copies and intermediate files.
    public static var workDirectory: URL {
        let dir = fm.temporaryDirectory.appendingPathComponent("Filee", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Where picked files are copied before conversion (iOS security-scoped URLs).
    public static var inboxDirectory: URL {
        let dir = workDirectory.appendingPathComponent("Inbox", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
