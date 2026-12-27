import AppKit
import Carbon.HIToolbox

/// A key with its modifiers, as a global shortcut takes it.
struct Shortcut: Codable, Equatable {
  var key: Int
  private var flags: UInt

  init(_ key: Int, _ modifiers: NSEvent.ModifierFlags) { (self.key, flags) = (key, modifiers.intersection(Self.all).rawValue) }

  static let all: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
  var modifiers: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: flags) }
}

/// The modifier held to draw, or tapped twice to draw without holding it.
enum DrawKey: String, CaseIterable, Codable {
  case control, option, command

  var modifier: NSEvent.ModifierFlags {
    switch self {
    case .control: .control
    case .option: .option
    case .command: .command
    }
  }
  var symbol: String {
    switch self {
    case .control: "⌃"
    case .option: "⌥"
    case .command: "⌘"
    }
  }
}

/// What the Settings window changes. The app writes it, and each session reads it when it starts.
enum Settings {
  enum Action: String, CaseIterable {
    /// `open` works everywhere, the others only during a session.
    case open, send, mute, undo

    var standard: Shortcut {
      switch self {
      case .open: Shortcut(kVK_ANSI_W, [.control, .option])
      case .send: Shortcut(kVK_Return, .control)
      case .mute: Shortcut(kVK_Space, .option)
      case .undo: Shortcut(kVK_Escape, [])
      }
    }
  }

  // Both programs are in the same bundle, so this is the same for both.
  private static let store = UserDefaults.standard

  static func shortcut(_ action: Action) -> Shortcut {
    store.data(forKey: "shortcut.\(action.rawValue)").flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? action.standard
  }
  static func set(_ shortcut: Shortcut, for action: Action) {
    store.set(try? JSONEncoder().encode(shortcut), forKey: "shortcut.\(action.rawValue)")
  }

  static var drawKey: DrawKey {
    get { store.string(forKey: "drawKey").flatMap(DrawKey.init) ?? .control }
    set { store.set(newValue.rawValue, forKey: "drawKey") }
  }
  /// Words dictation should expect, one per line.
  static var vocabulary: String {
    get { store.string(forKey: "vocabulary") ?? "Jira" }
    set { store.set(newValue, forKey: "vocabulary") }
  }
  static var hasVoiceCommands: Bool {
    get { store.object(forKey: "voiceCommands") as? Bool ?? true }
    set { store.set(newValue, forKey: "voiceCommands") }
  }
  /// Whether to listen to the others in a Zoom meeting too.
  static var hearsZoom: Bool {
    get { store.bool(forKey: "hearsZoom") }
    set { store.set(newValue, forKey: "hearsZoom") }
  }
  /// Whether the agent is told how to speak, and may.
  static var agentSpeaks: Bool {
    get { store.object(forKey: "agentSpeaks") as? Bool ?? true }
    set { store.set(newValue, forKey: "agentSpeaks") }
  }
  static var daysKept: Int {
    get { store.object(forKey: "daysKept") as? Int ?? 30 }
    set { store.set(newValue, forKey: "daysKept") }
  }
}
