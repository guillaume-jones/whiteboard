import AppKit

/// Finds where messages go when the user starts Whiteboard from here instead of from an integration: the terminal tab in front,
/// if there are scripts for that terminal in the app's `terminals` folder, and otherwise the text field in front.
enum Terminals {
  /// See `Inserter`.
  private static let elsewhere = Request(origin: "elsewhere", name: "Text field or clipboard", command: [Bundle.main.executablePath!, "insert"])

  static func name(of request: Request) -> String { request.origin == elsewhere.origin ? Inserter.destination : request.name }

  private static let folder = Bundle.main.resourceURL!.appendingPathComponent("terminals")

  private static func scripts(for app: NSRunningApplication?) -> URL? {
    guard let id = app?.bundleIdentifier else { return nil }
    let scripts = folder.appendingPathComponent(id)
    return FileManager.default.isExecutableFile(atPath: scripts.appendingPathComponent("locate").path) ? scripts : nil
  }

  /// Where messages would go if a session started now, without asking the terminal for its tab.
  static var expected: String {
    let front = NSWorkspace.shared.frontmostApplication
    return scripts(for: front) == nil ? elsewhere.name : front?.localizedName ?? elsewhere.name
  }

  static func locate() async -> Request {
    let front = NSWorkspace.shared.frontmostApplication
    guard let front, let scripts = scripts(for: front) else {
      Inserter.start(in: front)
      return elsewhere
    }
    return await withCheckedContinuation { done in
      DispatchQueue.global().async {
        let lines = run(scripts.appendingPathComponent("locate"), limit: asksToControl(front) ? 60 : 3)?.split(separator: "\n").map(String.init)
        guard let lines, lines.count == 2 else { return done.resume(returning: elsewhere) }
        done.resume(returning: Request(
          origin: "terminal \(lines[0])", name: lines[1], command: [scripts.appendingPathComponent("deliver").path, lines[0]]))
      }
    }
  }

  /// Whether macOS will first ask the user if Whiteboard may control the terminal.
  private static func asksToControl(_ app: NSRunningApplication) -> Bool {
    let target = NSAppleEventDescriptor(processIdentifier: app.processIdentifier)
    return AEDeterminePermissionToAutomateTarget(target.aeDesc, typeWildCard, typeWildCard, false) == errAEEventWouldRequireUserConsent
  }

  /// What a script prints, or nil if it fails or takes longer than `limit` seconds.
  private static func run(_ script: URL, limit: Double) -> String? {
    let (process, output, ended) = (Process(), Pipe(), DispatchSemaphore(value: 0))
    process.executableURL = script
    process.standardOutput = output
    process.terminationHandler = { _ in ended.signal() }
    guard (try? process.run()) != nil else { return nil }
    guard ended.wait(timeout: .now() + limit) == .success else {
      kill(process.processIdentifier, SIGKILL)
      return nil
    }
    return process.terminationStatus == 0 ? String(decoding: output.fileHandleForReading.availableData, as: UTF8.self) : nil
  }
}
