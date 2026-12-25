import AppKit
import Carbon.HIToolbox

/// Keys taken from other apps for as long as they are needed.
@MainActor final class HotKeys {
  enum Key: UInt32 {
    case undo = 1, mute, send
  }

  private let shortcuts: [Key: Shortcut] = [
    .undo: Settings.shortcut(.undo), .mute: Settings.shortcut(.mute), .send: Settings.shortcut(.send),
  ]
  private var taken: [Key: EventHotKeyRef] = [:]
  private let onPress: (Key) -> Void

  init(onPress: @escaping (Key) -> Void) {
    self.onPress = onPress
    var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetEventDispatcherTarget(),
      { _, event, hotKeys in
        var id = EventHotKeyID()
        GetEventParameter(
          event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
        let this = Unmanaged<HotKeys>.fromOpaque(hotKeys!).takeUnretainedValue()
        if let key = Key(rawValue: id.id) { MainActor.assumeIsolated { this.onPress(key) } }
        return noErr
      }, 1, &pressed, Unmanaged.passRetained(self).toOpaque(), nil)
  }

  /// Takes a key, or gives it back.
  func take(_ key: Key, when wanted: Bool) {
    if wanted && taken[key] == nil {
      var hotKey: EventHotKeyRef?
      let id = EventHotKeyID(signature: 0x4356_4153, id: key.rawValue)
      let shortcut = shortcuts[key]!
      RegisterEventHotKey(UInt32(shortcut.key), shortcut.carbonModifiers, id, GetEventDispatcherTarget(), 0, &hotKey)
      taken[key] = hotKey
    } else if !wanted, let hotKey = taken.removeValue(forKey: key) {
      UnregisterEventHotKey(hotKey)
    }
  }
}

extension Shortcut {
  /// As Carbon has them.
  var carbonModifiers: UInt32 {
    let codes: [(NSEvent.ModifierFlags, Int)] = [(.control, controlKey), (.option, optionKey), (.shift, shiftKey), (.command, cmdKey)]
    return codes.filter { modifiers.contains($0.0) }.reduce(0) { $0 | UInt32($1.1) }
  }
}
