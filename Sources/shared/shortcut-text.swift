import AppKit
import Carbon.HIToolbox

extension Shortcut {
  /// Like "⌃ + ↩".
  var text: String {
    let symbols: [(NSEvent.ModifierFlags, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
    return (symbols.filter { modifiers.contains($0.0) }.map(\.1) + [Self.names[key] ?? typed ?? "key \(key)"]).joined(separator: " + ")
  }

  private static let names: [Int: String] = [
    kVK_Return: "↩", kVK_ANSI_KeypadEnter: "⌤", kVK_Tab: "⇥", kVK_Space: "Space", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
    kVK_Escape: "Escape", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_Home: "↖", kVK_End: "↘",
    kVK_PageUp: "⇞", kVK_PageDown: "⇟", kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
    kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12", kVK_F13: "F13", kVK_F14: "F14",
    kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
  ]

  /// What the key types on the current keyboard layout.
  private var typed: String? {
    guard let source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
      let property = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData)
    else { return nil }
    let layout = Unmanaged<CFData>.fromOpaque(property).takeUnretainedValue() as Data
    var (deadKeys, length, characters) = (UInt32(0), 0, [UniChar](repeating: 0, count: 4))
    let status = layout.withUnsafeBytes {
      UCKeyTranslate(
        $0.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(key), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()),
        OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters)
    }
    let text = String(decoding: characters.prefix(length), as: UTF16.self).trimmingCharacters(in: .controlCharacters.union(.whitespaces))
    return status == noErr && !text.isEmpty ? text.uppercased() : nil
  }
}
