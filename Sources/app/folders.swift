import Foundation

/// Where Whiteboard keeps its files.
enum Folders {
  static let home = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".whiteboard")
  static let speech = home.appendingPathComponent("speech/model")
  static let voice = home.appendingPathComponent("speech/kokoro-multi-lang-v1_0")
  static let screenshots = home.appendingPathComponent("screenshots")
  static let requests = home.appendingPathComponent("requests")

  static func create(_ folder: URL) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
  }

  static func createForSession() throws -> URL {
    let name = Date().formatted(.verbatim(
      "\(year: .defaultDigits)-\(month: .twoDigits)-\(day: .twoDigits)-\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased))\(minute: .twoDigits)\(second: .twoDigits)-\(secondFraction: .fractional(3))",
      timeZone: .current, calendar: Calendar(identifier: .gregorian)))
    let folder = screenshots.appendingPathComponent(name)
    try create(folder)
    return folder
  }

  /// Deletes the screenshots of sessions older than what the settings say.
  static func deleteOldScreenshots() {
    let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey]
    let oldest = Date(timeIntervalSinceNow: -Double(Settings.daysKept) * 24 * 60 * 60)
    guard (try? screenshots.resourceValues(forKeys: keys))?.isSymbolicLink == false,
      let sessions = try? FileManager.default.contentsOfDirectory(at: screenshots, includingPropertiesForKeys: Array(keys))
    else { return }
    for session in sessions {
      // Of a symbolic link, these are its own and not those of what it points to.
      guard let values = try? session.resourceValues(forKeys: keys), values.isDirectory == true, values.isSymbolicLink == false,
        let changed = values.contentModificationDate, changed < oldest
      else { continue }
      try? FileManager.default.removeItem(at: session)
    }
  }
}
