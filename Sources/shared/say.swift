import Foundation

/// What the agent says to the user, passed from its `whiteboard say` to the session under way.
enum Say {
  static let longest = 100
  static let port = "io.github.guillaume-jones.whiteboard.say" as CFString

  static let introduction = """
    Only when relevant, at most once per turn, to directly alert the user to a specific answer they've asked for or a question \
    that blocks you, use `~/.local/bin/whiteboard say "..."`. It is read aloud, and can have at most \(longest) characters.
    """

  /// Returns what went wrong, if anything.
  static func send(_ text: String) -> String? {
    let text = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    guard !text.isEmpty else { return "usage: whiteboard say <text>" }
    guard text.count <= longest else { return "Not said: that is \(text.count) characters, and at most \(longest) are allowed" }
    guard Settings.agentSpeaks else { return "Not said: the user turned this off in Whiteboard's settings" }
    guard let session = CFMessagePortCreateRemote(nil, port) else { return "Not said: Whiteboard has no session for an agent" }
    let status = CFMessagePortSendRequest(session, 0, Data(text.utf8) as CFData, 3, 0, nil, nil)
    return status == kCFMessagePortSuccess ? nil : "Not said: Whiteboard did not respond"
  }
}
