import Foundation

enum BackupService {
    /// Writes a timestamped copy alongside the original file before mutation.
    /// Returns the backup URL when one is created.
    @discardableResult
    static func backup(_ url: URL) throws -> URL? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return nil }
        let stamp = ISO8601DateFormatter.backupFormatter.string(from: Date())
        let backupURL = url.appendingPathExtension("bak.\(stamp)")
        try fm.copyItem(at: url, to: backupURL)
        return backupURL
    }
}

private extension ISO8601DateFormatter {
    static let backupFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMdd-HHmmss"
        f.timeZone = TimeZone.current
        return f
    }()
}
