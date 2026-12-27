import AVFoundation

/// Runs whiteboard-session, one at a time.
@MainActor final class Sessions {
  private(set) var current: Request?
  private(set) var isStopping = false
  private var process: Process?
  /// Starts once the current one has ended.
  private var next: Request?
  private let onChange: () -> Void
  private let onFailure: (String) -> Void

  init(onChange: @escaping () -> Void, onFailure: @escaping (String) -> Void) { (self.onChange, self.onFailure) = (onChange, onFailure) }

  /// Stops the session if it is for the same origin, and otherwise starts one in its place.
  func toggle(_ request: Request) {
    let wanted = isStopping ? next : current
    stop()
    if wanted?.origin != request.origin { next = request }
    startNext()
  }

  func stop() {
    next = nil
    guard let process, process.isRunning, !isStopping else { return }
    isStopping = true
    // `terminate()` could also reach a delivery the session has under way.
    kill(process.processIdentifier, SIGTERM)
    onChange()
  }

  private func startNext() {
    guard current == nil, let request = next else { return }
    next = nil
    // The session asks too, but this process would not notice the answer to that.
    AVCaptureDevice.requestAccess(for: .audio) { _ in }
    let (process, output) = (Process(), Pipe())
    let folder: URL
    do {
      folder = try Folders.createForSession()
      process.executableURL = Bundle.main.url(forAuxiliaryExecutable: "whiteboard-session")
      process.arguments = [
        Folders.speech.appendingPathComponent("whisper-large-v3-turbo-Q4_K_M.gguf").path,
        Folders.speech.appendingPathComponent("silero-vad-v6.2-F32.gguf").path,
        Folders.voice.path, "manual", folder.path,
      ] + request.command
      process.standardOutput = output
      try process.run()
    } catch { return onFailure("Whiteboard could not start: \(error.localizedDescription)") }
    (self.process, current) = (process, request)
    onChange()

    DispatchQueue.global().async {
      let said = output.fileHandleForReading.readDataToEndOfFile()
      process.waitUntilExit()
      // Deletes it only if it is empty.
      rmdir(folder.path)
      DispatchQueue.main.async { MainActor.assumeIsolated { self.ended(said) } }
    }
  }

  private func ended(_ said: Data) {
    (process, current, isStopping) = (nil, nil, false)
    onChange()
    struct End: Decodable { let outcome, summary: String }
    let end = said.split(separator: UInt8(ascii: "\n")).last.flatMap { try? JSONDecoder().decode(End.self, from: $0) }
    if end?.outcome != "success" { onFailure(end?.summary ?? "Whiteboard stopped unexpectedly") }
    startNext()
  }
}
