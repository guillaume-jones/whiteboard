# Whiteboard

Draw and talk over any window to guide a coding agent in real time. Dictation and speech run locally.

![Two marks drawn on a web page, with what was said about them below](Resources/screenshot.png)

## Install

Run:

```sh
./install
```

It needs:

- an Apple Silicon Mac
- An up-to-date version of Apple's Command Line Tools.

The first time, it downloads 880 MB of speech models: OpenAI's Whisper for local dictation, and Kokoro for the agent's voice. The voice is 330 MB of that, and is skipped if you turned **Text to speech** off.

Once opened, a human will need to give permissions, by clicking **Allow…** next to each permission in the Whiteboard settings.

To update, pull and run `./install` again. To remove everything, run `./uninstall`.

## Use

Press `⌃⌥W` where your messages should go, then click a window to draw on, or the menu bar for the whole screen. Messages go to:

- **An agent in a terminal:** that exact agent session, even in background. Works with Herdr, tmux, Terminal, Ghostty 1.4, iTerm2, WezTerm or kitty.
- **A text field in another app:** copied into the field.
- **Anywhere else:** copied to the clipboard.

### Commands

Hotkeys can be adjusted, and voice commands turned off, in Whiteboard settings.

| To                                      | Do                              | Or say                                 |
| --------------------------------------- | ------------------------------- | -------------------------------------- |
| Draw                                    | Hold `⌃` and drag               |                                        |
| Draw a box                              | Hold `⌃⇧` and drag              |                                        |
| Draw a straight line                    | Hold `⌃`, click, then `⇧`-click |                                        |
| Draw without holding a key              | Tap `⌃` twice                   | "whiteboard autodraw"                  |
| Send                                    | `⌃↩`                            | "whiteboard send"                      |
| Send after each pause, or stop doing so | `⌃↩` with nothing to send       | "whiteboard autosend"                  |
| Undo the last mark                      | `Esc`                           | "whiteboard undo"                      |
| Start over                              |                                 | "whiteboard reset"                     |
| Mute or unmute                          | `⌥Space`                        | "whiteboard mute", "whiteboard unmute" |
| Close                                   | `⌃⌥W`                           | "whiteboard quit"                      |

### The agent's voice

An agent in a terminal can answer or ask something aloud, in at most 100 characters. It shows in a bubble with an orange glow at the top of the window, and is spoken at the next pause. Your microphone is ignored while it speaks, so it doesn't hear itself.

Whiteboard tells the agent how with your first message: `whiteboard say "Yes, we do."`. To turn this off, use **Text to speech** in Whiteboard settings.

### Zoom

To let others in a Zoom meeting talk to your agent, turn on **Listen to Zoom** in Whiteboard settings. It applies from the next drawing session, and needs the Zoom desktop app. Wear headphones, or your microphone will hear them a second time.

For them to hear the agent, share your screen with sound.

### Terminal notes

- Agents over SSH can't read your screenshots, so messages there go to the clipboard.
- Inside tmux or a terminal, a message is refused if the agent has exited and only a shell is left.
- kitty needs `allow_remote_control socket-only` and `listen_on unix:/tmp/kitty` in its settings.
- To support another terminal, add a folder named after its bundle id to [terminals](terminals), with a `locate` and a `deliver` script like the others.
- Claude Code may ask before it reads each screenshot. To avoid that, add `"Read(~/.whiteboard/screenshots/**)"` to `permissions.allow` in `~/.claude/settings.json`. For the agent to speak without asking, add `"Bash(~/.local/bin/whiteboard say:*)"`.

Other tools can start Whiteboard with their own way to deliver messages. See [main.swift](Sources/app/main.swift).
