import AppKit

/// Whiteboard in the menu bar.
@MainActor final class Menu: NSObject, NSMenuDelegate {
  private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  private let sessions: Sessions
  private let onToggle, onSettings: () -> Void

  init(sessions: Sessions, onToggle: @escaping () -> Void, onSettings: @escaping () -> Void) {
    (self.sessions, self.onToggle, self.onSettings) = (sessions, onToggle, onSettings)
    super.init()
    let menu = NSMenu()
    menu.delegate = self
    menu.autoenablesItems = false
    item.menu = menu
    update()
  }

  private static let icon: NSImage = {
    let icon = Bundle.main.image(forResource: "MenuBar")!
    icon.isTemplate = true
    return icon
  }()

  /// With a red dot in its corner. macOS only colors template images, which cannot have one.
  private static let activeIcon: NSImage = {
    let active = NSImage(size: icon.size, flipped: false) { frame in
      icon.draw(in: frame)
      NSColor.labelColor.set()
      frame.fill(using: .sourceAtop)
      let dot = NSRect(x: frame.maxX - 6, y: frame.maxY - 6, width: 6, height: 6)
      NSGraphicsContext.current?.compositingOperation = .clear
      NSBezierPath(ovalIn: dot.insetBy(dx: -1, dy: -1)).fill()
      NSGraphicsContext.current?.compositingOperation = .sourceOver
      NSColor.systemRed.set()
      NSBezierPath(ovalIn: dot).fill()
      return true
    }
    // Drawn again when the menu bar turns light or dark.
    active.cacheMode = .never
    return active
  }()

  /// Has a red dot during a session.
  func update() {
    let isActive = sessions.current != nil
    item.button?.image = isActive ? Self.activeIcon : Self.icon
    item.button?.setAccessibilityLabel(isActive ? "Whiteboard, drawing" : "Whiteboard")
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    let title = sessions.isStopping ? "Stopping Whiteboard…" : sessions.current == nil ? "Start Whiteboard" : "Stop Whiteboard"
    let toggle = add(title, #selector(self.toggle), to: menu)
    toggle.isEnabled = !sessions.isStopping
    let shortcut = Settings.shortcut(.open)
    toggle.keyEquivalent = shortcut.character
    toggle.keyEquivalentModifierMask = shortcut.modifiers
    add("Messages go to: \(sessions.current.map(Terminals.name) ?? Terminals.expected)", nil, to: menu).isEnabled = false
    menu.addItem(.separator())
    add("Settings…", #selector(openSettings), key: ",", to: menu)
    menu.addItem(.separator())
    add("Quit Whiteboard", #selector(NSApplication.terminate), key: "q", to: menu).target = NSApp
  }

  @discardableResult private func add(_ title: String, _ action: Selector?, key: String = "", to menu: NSMenu) -> NSMenuItem {
    let item = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
    item.target = self
    return item
  }

  @objc private func toggle() { onToggle() }
  @objc private func openSettings() { onSettings() }
}
