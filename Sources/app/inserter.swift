import AppKit

/// Puts messages in the text field the user started from, or on the clipboard if there is none that accepts them.
///
/// Only the process that found a text field can write in it, so the delivery command, `Whiteboard insert`, asks the app to.
enum Inserter {
  private static let portName = "\(Bundle.main.bundleIdentifier!).insert" as CFString
  /// Kept, as it closes otherwise.
  private static var port: CFMessagePort?
  private static let lock = NSLock()
  private static var field: FocusedField?
  /// Counts the searches, as a late one is of no use any more.
  private static var search = 0

  /// Where messages go, for the menu.
  static var destination: String { lock.withLock { field?.name } ?? "Clipboard" }

  /// Looks for the text field with the focus in an app, while the user picks a window.
  static func start(in app: NSRunningApplication?) {
    let current = forget()
    guard let app, AXIsProcessTrusted() else { return }
    DispatchQueue.global(qos: .userInitiated).async {
      let found = FocusedField(in: app)
      lock.withLock { if search == current { field = found } }
    }
  }

  @discardableResult static func forget() -> Int {
    lock.withLock {
      field = nil
      search += 1
      return search
    }
  }

  /// Answers the delivery commands.
  static func listen() {
    port = CFMessagePortCreateLocal(nil, portName, { _, _, message, _ in
      let isWritten = Inserter.write(String(decoding: message! as Data, as: UTF8.self))
      return Unmanaged.passRetained(Data([isWritten ? 1 : 0]) as CFData)
    }, nil, nil)
    CFMessagePortSetDispatchQueue(port, DispatchQueue(label: "insertions"))
  }

  private static func write(_ message: String) -> Bool {
    if lock.withLock({ field })?.write(message) == true { return true }
    forget()
    return false
  }

  /// Runs as the delivery command.
  static func deliver(_ message: Data) {
    var answer: Unmanaged<CFData>?
    if let app = CFMessagePortCreateRemote(nil, portName) {
      CFMessagePortSendRequest(app, 0, message as CFData, 5, 15, CFRunLoopMode.defaultMode.rawValue, &answer)
    }
    if (answer?.takeRetainedValue() as Data?)?.first == 1 { return }
    NSPasteboard.general.clearContents()
    NSPasteboard.general.setString(String(decoding: message, as: UTF8.self), forType: .string)
  }
}
