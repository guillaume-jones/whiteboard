import AppKit

/// The text field the user was in when starting Whiteboard. Messages are written in it in the background, for the user to
/// check and send, as how to send them depends on the app.
final class FocusedField: @unchecked Sendable {
  let name: String
  private let app, element: AXUIElement
  private let isSingleLine: Bool
  /// Whether its app shows its elements only because it was asked to.
  private let isExposed: Bool
  /// What it held after the last message.
  private var written = ""

  /// The one with the focus in an app, if any. Chromium takes two seconds to show its elements the first time.
  init?(in app: NSRunningApplication) {
    self.app = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(self.app, 1)
    let window = Self.attribute(self.app, kAXFocusedWindowAttribute)
    var focused = Self.attribute(self.app, kAXFocusedUIElementAttribute)
    isExposed = focused == nil
    if isExposed {
      Self.expose(self.app, true)
      let asked = Date()
      while focused == nil, Date().timeIntervalSince(asked) < 4 {
        usleep(50_000)
        focused = Self.attribute(self.app, kAXFocusedUIElementAttribute)
      }
    }
    guard let focused, CFGetTypeID(focused) == AXUIElementGetTypeID(), Self.isEditable(focused as! AXUIElement),
      // The user can have gone to another window of the app by now.
      CFEqual(Self.attribute(focused as! AXUIElement, kAXWindowAttribute) ?? window, window)
    else {
      if isExposed { Self.expose(self.app, false) }
      return nil
    }
    element = focused as! AXUIElement
    isSingleLine = Self.attribute(element, kAXRoleAttribute) as? String != kAXTextAreaRole
    name = "Text field in \(app.localizedName ?? "an app")"
  }

  deinit { if isExposed { Self.expose(app, false) } }

  /// Writes a message where the cursor is. Returns whether it is there.
  func write(_ message: String) -> Bool {
    let before = value
    var text = isSingleLine ? message.split(whereSeparator: \.isNewline).joined(separator: " ") : message
    if !before.isEmpty, before.last?.isWhitespace == false { text = (isSingleLine ? " " : "\n\n") + text }

    AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFString)
    if holds(message) { return true }
    // Replaces everything, so only what is known to be plain text.
    guard value == before, before.isEmpty || before == written else { return false }
    AXUIElementSetAttributeValue(element, kAXValueAttribute as CFString, (before + text) as CFString)
    return holds(message)
  }

  private var value: String { Self.attribute(element, kAXValueAttribute) as? String ?? "" }

  /// Some apps only show a change a moment later, and with other spaces and line breaks.
  private func holds(_ message: String) -> Bool {
    let wanted = message.filter { !$0.isWhitespace }
    for _ in 0..<10 {
      let now = value
      if now.filter({ !$0.isWhitespace }).contains(wanted) {
        written = now
        return true
      }
      usleep(50_000)
    }
    return false
  }

  private static func isEditable(_ element: AXUIElement) -> Bool {
    guard [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole].contains(attribute(element, kAXRoleAttribute) as? String),
      attribute(element, kAXSubroleAttribute) as? String != kAXSecureTextFieldSubrole,
      // A terminal inside an editor would run the text.
      (attribute(element, "AXDOMClassList") as? [String])?.contains("xterm-helper-textarea") != true
    else { return false }
    return [kAXSelectedTextAttribute, kAXValueAttribute].contains { name in
      var isSettable = DarwinBoolean(false)
      AXUIElementIsAttributeSettable(element, name as CFString, &isSettable)
      return isSettable.boolValue
    }
  }

  /// Asks an app made with web technology to show its elements, or to stop.
  private static func expose(_ app: AXUIElement, _ wanted: Bool) {
    for name in ["AXManualAccessibility", "AXEnhancedUserInterface"] {
      AXUIElementSetAttributeValue(app, name as CFString, wanted as CFBoolean)
    }
  }

  private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
  }
}
