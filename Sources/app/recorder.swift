import AppKit
import Carbon.HIToolbox

/// Records a shortcut for one action at a time.
@MainActor final class Recorder: ObservableObject {
  @Published private(set) var recording: Settings.Action?
  /// Why the last shortcut was not taken.
  @Published private(set) var problem: (action: Settings.Action, text: String)?
  private let global: GlobalShortcut
  private var monitor: Any?

  init(global: GlobalShortcut) { self.global = global }

  func start(_ action: Settings.Action) {
    stop()
    (recording, problem) = (action, nil)
    // So that it can be pressed.
    global.release()
    monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { [weak self] event in
      guard event.type == .keyDown else {
        // After the click, which may be on the recorder itself.
        DispatchQueue.main.async { self?.stop() }
        return event
      }
      let shortcut = Shortcut(Int(event.keyCode), event.modifierFlags)
      MainActor.assumeIsolated { self?.record(shortcut, for: action) }
      return nil
    }
  }

  func stop() {
    guard recording != nil else { return }
    if let monitor { NSEvent.removeMonitor(monitor) }
    (monitor, recording) = (nil, nil)
    takeGlobal()
  }

  func reset() {
    stop()
    problem = nil
    Settings.Action.allCases.forEach { Settings.set($0.standard, for: $0) }
    takeGlobal()
  }

  private func record(_ shortcut: Shortcut, for action: Settings.Action) {
    let refusal = Self.refusal(shortcut, for: action)
    if refusal == nil { Settings.set(shortcut, for: action) }
    stop()
    if let refusal { problem = (action, "\(shortcut.text) \(refusal)") }
  }

  private func takeGlobal() {
    if !global.take() { problem = (.open, "\(Settings.shortcut(.open).text) is taken by another app") }
  }

  /// Why a shortcut cannot be used for an action, if so.
  static func refusal(_ shortcut: Shortcut, for action: Settings.Action) -> String? {
    if shortcut == Settings.shortcut(action) { return nil }
    if shortcut.modifiers.isDisjoint(with: [.control, .option, .command]) && !worksAlone.contains(shortcut.key) { return "needs ⌃, ⌥ or ⌘" }
    if let other = Settings.Action.allCases.first(where: { $0 != action && Settings.shortcut($0) == shortcut }) {
      return "is already used for “\(other.label)”"
    }
    return GlobalShortcut.isFree(shortcut) ? nil : "is taken by macOS or another app"
  }

  private static let worksAlone: Set<Int> = [
    kVK_Escape, kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12, kVK_F13, kVK_F14,
    kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
  ]
}

extension Settings.Action {
  var label: String {
    switch self {
    case .open: "Start or stop Whiteboard"
    case .send: "Send the message"
    case .mute: "Mute the microphone"
    case .undo: "Undo the last mark"
    }
  }
}
