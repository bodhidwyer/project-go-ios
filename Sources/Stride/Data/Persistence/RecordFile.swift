import Foundation

/// A list of records saved as one JSON file in Application Support.
///
/// PROJECT GO keeps very little on disk (drinks and walking plans), so the
/// whole list is rewritten on each change. Plain Codable builds the same way
/// in Xcode and in a SwiftPM build on Linux (xtool), where SwiftData's macros
/// aren't available. Writes are atomic, so a crash halfway through a save
/// leaves the last good file in place.
struct RecordFile<Record: Codable> {
    /// Where the list lives. `nil` keeps it in memory only, for sample data
    /// and tests.
    let url: URL?

    static var inMemory: RecordFile { RecordFile(url: nil) }

    /// `Application Support/ProjectGo/<name>.json` inside the app's container.
    static func named(_ name: String) -> RecordFile {
        var directory = URL.applicationSupportDirectory
            .appending(path: "ProjectGo", directoryHint: .isDirectory)
#if canImport(Darwin)
        // Earlier builds kept these files out of backups, so a new phone
        // lost its plans and water log. Clear that flag on older installs.
        if FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)) {
            var values = URLResourceValues()
            values.isExcludedFromBackup = false
            try? directory.setResourceValues(values)
        }
#endif
        return RecordFile(url: directory
            .appending(path: "\(name).json", directoryHint: .notDirectory))
    }

    /// Reads the saved list. No file yet means an empty list.
    ///
    /// A file that no longer decodes is renamed, never deleted, and the list
    /// starts empty, so one bad write can't stop the app from saving again.
    /// A file that can't be read at all throws, and the caller should leave
    /// it alone rather than save over it.
    func load() throws -> [Record] {
        guard let url, FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else { return [] }
        let data = try Data(contentsOf: url)
        do {
            return try JSONDecoder().decode([Record].self, from: data)
        } catch {
            let stamp = Int(Date.now.timeIntervalSince1970)
            let aside = url.deletingPathExtension().appendingPathExtension("unreadable-\(stamp).json")
            try? FileManager.default.moveItem(at: url, to: aside)
            return []
        }
    }

    func save(_ records: [Record]) throws {
        guard let url else { return }
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Plans and the water log go into the person's own iPhone backup, so
        // they survive a move to a new phone. The file stays protected until
        // the phone is first unlocked.
        let data = try JSONEncoder().encode(records)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}
