import AppKit
import Carbon

@MainActor final class App: NSObject, NSApplicationDelegate {
  private lazy var sessions = Sessions(onChange: { [unowned self] in sessionChanged() }, onFailure: { [unowned self] in show(problem: $0) })
  private lazy var shortcut = GlobalShortcut { [unowned self] in toggle() }
  private lazy var menu = Menu(sessions: sessions, onToggle: { [unowned self] in toggle() }, onSettings: { [unowned self] in settings.show() })
  private lazy var settings = SettingsWindow(shortcut: shortcut)
  private let cleanup = NSBackgroundActivityScheduler(identifier: "cleanup")
  private let terminated = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
  private var problem: NSAlert?
  private var isLocating = false
  private var isQuitting = false

  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.mainMenu = .standard
    menu.update()
    shortcut.take()
    Inserter.listen()

    Folders.deleteOldScreenshots()
    (cleanup.repeats, cleanup.interval) = (true, 24 * 60 * 60)
    cleanup.schedule { done in
      Folders.deleteOldScreenshots()
      done(.finished)
    }

    signal(SIGTERM, SIG_IGN)
    // Terminating waits for the session, whose end arrives on the main queue: this must not run on that itself.
    terminated.setEventHandler { RunLoop.main.perform { MainActor.assumeIsolated { NSApp.terminate(nil) } } }
    terminated.resume()

    let isByItself = notification.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? Bool == true
    let reason = NSAppleEventManager.shared().currentAppleEvent?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
    if isByItself && reason != OSType(keyAELaunchedAsLogInItem) { settings.show() }
  }

  /// Opened while it is running.
  func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
    settings.show()
    return false
  }

  func application(_ app: NSApplication, open files: [URL]) {
    files.compactMap(Request.init(file:)).forEach(sessions.toggle)
  }

  func applicationShouldTerminate(_ app: NSApplication) -> NSApplication.TerminateReply {
    guard sessions.current != nil else { return .terminateNow }
    isQuitting = true
    sessions.stop()
    // A session still delivering after this finishes on its own.
    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { app.reply(toApplicationShouldTerminate: true) }
    return .terminateLater
  }

  private func sessionChanged() {
    menu.update()
    if sessions.current == nil { Inserter.forget() }
    if isQuitting && sessions.current == nil { NSApp.reply(toApplicationShouldTerminate: true) }
  }

  private func toggle() {
    if sessions.current != nil { return sessions.stop() }
    guard !isLocating else { return }
    isLocating = true
    Task {
      let request = await Terminals.locate()
      isLocating = false
      if sessions.current == nil { sessions.toggle(request) }
    }
  }

  /// Floats without taking the focus from what the user types in.
  private func show(problem text: String) {
    problem?.window.close()
    let alert = NSAlert()
    alert.messageText = "Whiteboard stopped"
    alert.informativeText = text
    for (title, action) in [("OK", #selector(closeProblem)), ("Settings…", #selector(openSettings))] {
      let button = alert.addButton(withTitle: title)
      (button.target, button.action) = (self, action)
    }
    alert.layout()
    alert.window.level = .floating
    alert.window.center()
    alert.window.orderFrontRegardless()
    problem = alert
  }

  @objc private func closeProblem() {
    problem?.window.close()
    problem = nil
  }

  @objc private func openSettings() {
    closeProblem()
    settings.show()
  }
}

private extension NSMenu {
  /// Not visible, as Whiteboard is only in the menu bar, but its shortcuts work in the Settings window.
  static var standard: NSMenu {
    let menu = NSMenu()
    menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate), keyEquivalent: "q")
    menu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
    menu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
    menu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
    menu.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
    menu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    menu.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
    menu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
    let main = NSMenu()
    main.addItem(withTitle: "Whiteboard", action: nil, keyEquivalent: "").submenu = menu
    return main
  }
}
