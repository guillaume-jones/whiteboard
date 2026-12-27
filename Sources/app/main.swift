// Whiteboard: the menu bar app.
// The `whiteboard` command runs it too:
// whiteboard say <text>: speaks to the user during a session, for the agent.
// whiteboard toggle --origin <id> --name <label> -- <delivery command>...: starts drawing, with each message given to the
// command on its input, or stops if it was started for the same origin.
// whiteboard insert: the delivery command for text fields and the clipboard.
import AppKit

func fail(_ problem: String) -> Never {
  FileHandle.standardError.write(Data("\(problem)\n".utf8))
  exit(1)
}

let arguments = CommandLine.arguments.dropFirst()
if arguments.isEmpty {
  MainActor.assumeIsolated {
    let app = App()
    NSApplication.shared.delegate = app
    withExtendedLifetime(app) { NSApplication.shared.run() }
  }
} else if arguments.first == "insert" {
  Inserter.deliver(FileHandle.standardInput.readDataToEndOfFile())
} else if arguments.first == "say" {
  if let problem = Say.send(arguments.dropFirst().joined(separator: " ")) { fail(problem) }
} else {
  guard arguments.first == "toggle", let request = Request(arguments: Array(arguments.dropFirst())) else {
    fail("usage: whiteboard say <text>\n       whiteboard toggle --origin <id> --name <label> -- <delivery command>...")
  }
  if let problem = request.send() { fail(problem) }
}
