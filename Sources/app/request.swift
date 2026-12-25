import AppKit

/// Asks the running app for a session, or to stop the one it has for the same origin.
///
/// It is passed as a file in a folder only this user can write to, since it names a command to run: nothing a web page
/// can open or download may start one.
struct Request: Codable {
  let origin: String
  /// Where the messages go, for the menu.
  let name: String
  /// Given each message on its input. Fails with the reason on its output.
  let command: [String]

  /// Whiteboard toggle --origin <id> --name <label> -- <delivery command>...
  init?(arguments: [String]) {
    guard arguments.count > 5, arguments[0] == "--origin", arguments[2] == "--name", arguments[4] == "--" else { return nil }
    self.init(origin: arguments[1], name: arguments[3], command: Array(arguments[5...]))
  }

  init(origin: String, name: String, command: [String]) { (self.origin, self.name, self.command) = (origin, name, command) }

  /// Reads a request and deletes its file.
  init?(file: URL) {
    guard file.isFileURL, file.deletingLastPathComponent().resolvingSymlinksInPath() == Folders.requests.resolvingSymlinksInPath(),
      (try? file.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
    else { return nil }
    defer { try? FileManager.default.removeItem(at: file) }
    guard let data = try? Data(contentsOf: file), let request = try? JSONDecoder().decode(Self.self, from: data) else { return nil }
    self = request
  }

  /// Hands it to the app, starting that first if needed. Returns what went wrong, if anything.
  func send() -> String? {
    guard command[0].hasPrefix("/"), FileManager.default.isExecutableFile(atPath: command[0]) else {
      return "The delivery command must be the full path of a program: \(command[0])"
    }
    let file = Folders.requests.appendingPathComponent("\(UUID().uuidString).json")
    let open = Process()
    open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    open.arguments = ["-g", "-a", Bundle.main.bundlePath, file.path]
    do {
      try Folders.create(Folders.requests)
      try JSONEncoder().encode(self).write(to: file, options: .atomic)
      try open.run()
    } catch { return error.localizedDescription }
    open.waitUntilExit()
    if open.terminationStatus == 0 { return nil }
    try? FileManager.default.removeItem(at: file)
    return "Whiteboard could not be opened"
  }
}
