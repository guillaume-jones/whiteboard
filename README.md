# Whiteboard

Draw and talk over any window on your Mac to show a coding agent what to change. The agent gets your words, what is under each mark, and screenshots. Dictation runs on your Mac.

![Two marks drawn on a web page, with what was said about them below](Resources/screenshot.png)

## Install

Ask your agent to install it from this repository, or run:

```sh
./install
```

It needs a Mac with Apple silicon, macOS 14 or later and an up-to-date version of Apple's Command Line Tools. The first time, it downloads a 540 MB speech model.

Settings open at the end: click **Allow…** next to each permission. Only you can do this part, and only once. If you had already started drawing, quit Whiteboard and open it again.

Claude Code may ask before it reads each screenshot. To avoid that, add `"Read(~/.whiteboard/screenshots/**)"` to `permissions.allow` in `~/.claude/settings.json`.

To update, pull and run `./install` again. To remove everything, run `./uninstall`.

## Use

Press `⌃⌥W` where your messages should go, then click the window to draw on, or the menu bar for the whole screen. Messages go to:

- **An agent in a terminal:** Terminal, Ghostty 1.4, iTerm2, WezTerm or kitty, also inside tmux or Herdr. They are sent to that exact tab, in the background.
- **A text field in another app:** they are written in it, for you to send.
- **Anywhere else:** they are copied to the clipboard.

| To | Do | Or say |
| --- | --- | --- |
| Draw | Hold `⌃` and drag | |
| Draw a box | Hold `⌃⇧` and drag | |
| Draw a straight line | Hold `⌃`, click, then `⇧`-click | |
| Draw without holding a key | Tap `⌃` twice | "whiteboard autodraw" |
| Send | `⌃↩` | "whiteboard send" |
| Send after each pause, or stop doing so | `⌃↩` with nothing to send | "whiteboard autosend" |
| Undo the last mark | `Esc` | "whiteboard undo" |
| Start over | | "whiteboard reset" |
| Mute or unmute | `⌥Space` | "whiteboard stop recording", "whiteboard start recording" |
| Close | `⌃⌥W` | "whiteboard quit" |

Open Whiteboard from Spotlight to change the shortcuts, the words dictation should expect, and how long screenshots are kept.

## Notes

- kitty needs `allow_remote_control socket-only` and `listen_on unix:/tmp/kitty` in its settings.
- Agents over SSH can't read your screenshots, so messages there go to the clipboard.
- Inside tmux or a terminal, a message is refused if the agent has exited and only a shell is left.
- To support another terminal, add a folder named after its bundle id to [terminals](terminals), with a `locate` and a `deliver` script like the others.
- Other tools can start Whiteboard with their own way to deliver messages. See [main.swift](Sources/app/main.swift).
