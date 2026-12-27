import AVFoundation
import ServiceManagement
import SwiftUI

@MainActor final class SettingsWindow: NSObject, NSWindowDelegate {
  private let recorder: Recorder
  private var window: NSWindow?

  init(shortcut: GlobalShortcut) { recorder = Recorder(global: shortcut) }

  func show() {
    if window == nil {
      let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(recorder: recorder, values: SettingsValues())))
      window.title = "Whiteboard Settings"
      window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
      window.isReleasedWhenClosed = false
      window.delegate = self
      window.center()
      self.window = window
    }
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ notification: Notification) {
    // Saves a number still being typed.
    window?.makeFirstResponder(nil)
    window = nil
  }
  func windowDidResignKey(_ notification: Notification) { recorder.stop() }
}

struct SettingsView: View {
  @ObservedObject var recorder: Recorder
  @ObservedObject var values: SettingsValues
  @ObservedObject private var download = VoiceDownload.shared

  var body: some View {
    Form {
      Section {
        ForEach(Settings.Action.allCases, id: \.self) { action in
          LabeledContent {
            Button(recorder.recording == action ? "Press the keys…" : Settings.shortcut(action).text) { recorder.start(action) }
          } label: {
            Text(action.label)
            if let problem = recorder.problem, problem.action == action { Text(problem.text).foregroundStyle(.red) }
          }
        }
        Picker(selection: $values.drawKey) {
          ForEach(DrawKey.allCases, id: \.self) { Text("\($0.symbol) \($0.rawValue.capitalized)").tag($0) }
        } label: {
          Text("Draw")
          Text("Hold it to draw, or tap it twice to draw without holding it")
        }
        Button("Reset to Defaults") {
          recorder.reset()
          values.drawKey = .control
        }
      } header: {
        Text("Shortcuts")
      }

      Section {
        TextEditor(text: $values.vocabulary)
          .font(.body.monospaced())
          .frame(height: 80)
      } header: {
        Text("Vocabulary")
        Text("Words dictation should expect, one per line")
      }

      Section("General") {
        Toggle(isOn: $values.hasVoiceCommands) {
          HStack(spacing: 4) {
            Text("Voice commands")
            Button { values.showsCommands = true } label: { Image(systemName: "info.circle") }
              .buttonStyle(.borderless)
              .accessibilityLabel("List voice commands")
              .popover(isPresented: $values.showsCommands, arrowEdge: .bottom) { VoiceCommandList() }
          }
          Text("Like “whiteboard send”")
        }
        Toggle(isOn: $values.agentSpeaks) {
          Text("Text to speech")
          Text("Lets the agent speak for up to \(Say.longest) chars per turn")
          if let problem = download.problem { Text(problem).foregroundStyle(.red) }
        }
        if let progress = download.progress {
          ProgressView(value: progress) { Text("Downloading the voice (330 MB)") }
        }
        Toggle(isOn: $values.hearsZoom) {
          Text("Listen to Zoom")
          Text("Others in a meeting can dictate and use voice commands too")
        }
        LabeledContent("Days to keep screenshots") {
          TextField("", value: $values.daysKept, format: .number.grouping(.never))
            .labelsHidden()
            .multilineTextAlignment(.trailing)
            .frame(width: 100)
        }
        Toggle(isOn: Binding(get: { values.opensAtLogin }, set: values.setOpensAtLogin)) {
          Text("Open at login")
          if let loginProblem = values.loginProblem { Text(loginProblem).foregroundStyle(.red) }
        }
      }

      Section("Permissions") {
        ForEach(values.permissions, id: \.name) { permission in
          LabeledContent {
            Text(permission.state).foregroundStyle(permission.isAllowed ? .green : .secondary)
            if !permission.isAllowed { Button("Allow…", action: permission.ask) }
          } label: {
            Text(permission.name)
            Text(permission.use)
          }
        }
      }
    }
    .formStyle(.grouped)
    .frame(minWidth: 520, idealWidth: 520, minHeight: 400, idealHeight: 760)
    .onAppear { if values.agentSpeaks { download.start() } }
    .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in values.refresh() }
  }
}

struct VoiceCommandList: View {
  private let commands = [
    ("send", "Send the message"),
    ("autosend", "Send after each pause, or stop doing so"),
    ("autodraw", "Draw without holding a key, or stop doing so"),
    ("undo", "Undo the last mark"),
    ("reset", "Start over"),
    ("mute", "Mute"),
    ("unmute", "Unmute"),
    ("quit", "Close"),
  ]

  var body: some View {
    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
      ForEach(commands, id: \.0) { command, use in
        GridRow {
          Text("“whiteboard \(command)”")
          Text(use).foregroundStyle(.secondary)
        }
      }
    }
    .font(.callout)
    .fixedSize()
    .padding(12)
  }
}

/// The settings as the window shows them, each saved when it changes.
@MainActor final class SettingsValues: ObservableObject {
  @Published var drawKey = Settings.drawKey { didSet { Settings.drawKey = drawKey } }
  @Published var vocabulary = Settings.vocabulary { didSet { Settings.vocabulary = vocabulary } }
  @Published var hasVoiceCommands = Settings.hasVoiceCommands { didSet { Settings.hasVoiceCommands = hasVoiceCommands } }
  @Published var hearsZoom = Settings.hearsZoom { didSet { Settings.hearsZoom = hearsZoom } }
  @Published var agentSpeaks = Settings.agentSpeaks {
    didSet {
      Settings.agentSpeaks = agentSpeaks
      if agentSpeaks { VoiceDownload.shared.start() }
    }
  }
  @Published var daysKept = Settings.daysKept {
    didSet {
      if daysKept < 1 { daysKept = 1 }
      Settings.daysKept = daysKept
    }
  }
  @Published var showsCommands = false
  @Published private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
  @Published private(set) var loginProblem: String?
  @Published private(set) var permissions = Permission.all

  /// Reads again what can change in System Settings.
  func refresh() {
    let (login, all) = (SMAppService.mainApp.status == .enabled, Permission.all)
    if opensAtLogin != login { opensAtLogin = login }
    if permissions != all { permissions = all }
  }

  func setOpensAtLogin(_ wanted: Bool) {
    do {
      try wanted ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
      loginProblem = nil
    } catch { loginProblem = error.localizedDescription }
    opensAtLogin = SMAppService.mainApp.status == .enabled
    if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
  }
}

/// Downloads the agent's voice if it is missing. Goes on when the Settings window closes.
@MainActor final class VoiceDownload: ObservableObject {
  static let shared = VoiceDownload()
  /// From 0 to 1 while it runs.
  @Published private(set) var progress: Double?
  @Published private(set) var problem: String?

  func start() {
    guard progress == nil else { return }
    problem = nil
    guard !FileManager.default.fileExists(atPath: Folders.voice.path) else { return }
    let (process, errors) = (Process(), Pipe())
    process.executableURL = URL(fileURLWithPath: "/bin/zsh")
    process.arguments = ["-f", Bundle.main.path(forResource: "speech", ofType: "sh")!, "voice"]
    // From a terminal in the Documents folder, zsh would look there, and macOS ask to allow it.
    (process.environment, process.currentDirectoryURL) = (["HOME": NSHomeDirectory(), "PATH": "/usr/bin:/bin"], URL(fileURLWithPath: "/"))
    (process.standardOutput, process.standardError) = (FileHandle.nullDevice, errors)
    do { try process.run() } catch { return problem = error.localizedDescription }
    progress = 0
    DispatchQueue.global().async {
      var said = ""
      while case let data = errors.fileHandleForReading.availableData, !data.isEmpty {
        said += String(decoding: data, as: UTF8.self)
        guard let percent = said.matches(of: #/([\d.]+)%/#).last.flatMap({ Double($0.1) }) else { continue }
        // Only the end matters, which can be half a number.
        said = String(said.suffix(500))
        DispatchQueue.main.async { MainActor.assumeIsolated { self.progress = percent / 100 } }
      }
      process.waitUntilExit()
      // Between its own messages are those of curl, with its progress.
      let reason = said.split(whereSeparator: \.isNewline).last { !$0.contains("%") && !$0.contains("#") && !$0.hasPrefix("Downloading") }
      let problem = process.terminationStatus == 0 ? nil : reason.map(String.init) ?? "The download was interrupted"
      DispatchQueue.main.async { MainActor.assumeIsolated { (self.progress, self.problem) = (nil, problem) } }
    }
  }
}

struct Permission: Equatable {
  let name: String
  let use: String
  let isAllowed: Bool
  var state: String { isAllowed ? "Allowed" : "Not allowed" }
  private let page: String
  /// Returns whether the user must then allow it in System Settings.
  private let request: () -> Bool

  private init(_ name: String, _ use: String, _ page: String, _ isAllowed: Bool, request: @escaping () -> Bool) {
    (self.name, self.use, self.page, self.isAllowed, self.request) = (name, use, page, isAllowed, request)
  }

  static func == (one: Permission, other: Permission) -> Bool { one.name == other.name && one.isAllowed == other.isAllowed }

  /// macOS lists an app in its settings once it has asked, and only asks the user the first time.
  func ask() {
    guard request() else { return }
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(page)")!)
  }

  /// Reading these does not ask the user for them.
  static var all: [Permission] {
    [
      Permission("Screen Recording", "For the screenshots", "ScreenCapture", CGPreflightScreenCaptureAccess()) { !CGRequestScreenCaptureAccess() },
      Permission("Accessibility", "To describe what is under each mark", "Accessibility", AXIsProcessTrusted()) {
        !AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
      },
      Permission("Microphone", "For dictation", "Microphone", AVCaptureDevice.authorizationStatus(for: .audio) == .authorized) {
        guard AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined else { return true }
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        return false
      },
    ]
  }
}
