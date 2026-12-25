import AppKit
import Carbon.HIToolbox

/// The shortcut that starts and stops Whiteboard from any app.
@MainActor final class GlobalShortcut {
  private var hotKey: EventHotKeyRef?
  private let onPress: () -> Void

  init(onPress: @escaping () -> Void) {
    self.onPress = onPress
    var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetEventDispatcherTarget(),
      { _, _, this in
        MainActor.assumeIsolated { Unmanaged<GlobalShortcut>.fromOpaque(this!).takeUnretainedValue().onPress() }
        return noErr
      }, 1, &pressed, Unmanaged.passRetained(self).toOpaque(), nil)
  }

  /// Takes the shortcut in the settings. Returns whether it could.
  @discardableResult func take() -> Bool {
    release()
    hotKey = Self.register(Settings.shortcut(.open))
    return hotKey != nil
  }

  func release() {
    if let hotKey { UnregisterEventHotKey(hotKey) }
    hotKey = nil
  }

  /// Whether macOS and other apps leave a shortcut free. macOS only tells of apps that took theirs exclusively.
  static func isFree(_ shortcut: Shortcut) -> Bool {
    var list: Unmanaged<CFArray>?
    CopySymbolicHotKeys(&list)
    let system = list?.takeRetainedValue() as? [[String: Any]] ?? []
    let isSystem = system.contains {
      guard $0[kHISymbolicHotKeyEnabled] as? Bool == true, $0[kHISymbolicHotKeyCode] as? Int == shortcut.key,
        let modifiers = $0[kHISymbolicHotKeyModifiers] as? Int
      else { return false }
      // Arrows and function keys always come with fn.
      return modifiers == shortcut.carbonModifiers || shortcut.isFunctionKey && modifiers & ~Int(kEventKeyModifierFnMask) == shortcut.carbonModifiers
    }
    guard !isSystem, let hotKey = register(shortcut) else { return false }
    UnregisterEventHotKey(hotKey)
    return true
  }

  private static func register(_ shortcut: Shortcut) -> EventHotKeyRef? {
    var hotKey: EventHotKeyRef?
    RegisterEventHotKey(
      UInt32(shortcut.key), UInt32(shortcut.carbonModifiers), EventHotKeyID(signature: 0x5748_4244, id: 0), GetEventDispatcherTarget(),
      OptionBits(kEventHotKeyExclusive), &hotKey)
    return hotKey
  }
}

extension Shortcut {
  /// What the key types without its modifiers, as menus take it.
  var character: String {
    CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(key), keyDown: true).flatMap(NSEvent.init(cgEvent:))?.charactersIgnoringModifiers ?? ""
  }
}

private extension Shortcut {
  var isFunctionKey: Bool { character.unicodeScalars.first.map { (0xF700...0xF8FF).contains($0.value) } ?? false }
  var carbonModifiers: Int {
    let all: [(NSEvent.ModifierFlags, Int)] = [(.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
    return all.filter { modifiers.contains($0.0) }.reduce(0) { $0 | $1.1 }
  }
}
