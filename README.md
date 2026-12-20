# Voice Send

Hold **Left Control**, speak, release — your dictated text is sent automatically. No Enter key, no mouse click.

Voice Send is a small macOS menu-bar tool that adds "release to send" on top of the
**WeChat Input Method (WeType)** voice input. It does not do speech recognition itself:
WeType types the text, and Voice Send waits until the text has settled and then presses
the app's send button.

> Not affiliated with Tencent, WeChat, Feishu/Lark, Anthropic, OpenAI, Google or Meta.
> All product names belong to their owners.

## Two ways to dictate

| Gesture | Result |
|---|---|
| Hold **Left Control**, speak, release | Text is typed and **sent automatically** |
| Use WeType's other voice hotkey (e.g. **Command**), speak | Text is typed, **nothing is sent** — you review and send it yourself |

Voice Send only reacts to the Left Control hold, so the second mode is never affected.

## Supported apps

Status below is what was actually observed on a real Mac (macOS, WeType), not just in simulation.

| App | How it sends | Real-machine status |
|---|---|---|
| Claude (desktop) | Presses the send button via Accessibility | Works, long dictation (20 s+) tested |
| ChatGPT / Codex (desktop) | Presses the send button | Works, 30 s dictation tested |
| Feishu / Lark (desktop) | Presses the send button | Works, 19 s dictation tested |
| WeChat (desktop) | Clicks the green "Send" button (see below) | Works, 27 s dictation tested. **Off by default** |
| Gemini (desktop) | Presses the send button | Works for short dictation; long dictation not yet verified |
| Muse | Presses the send button | Recognised, **no successful real send recorded yet** |
| Browsers | — | **Not supported yet** (code exists but is not enabled) |

### WeChat is special

WeChat does not expose its input box or send button to Accessibility, and it ignores a posted
Return key. Voice Send therefore:

1. takes a screenshot of the WeChat window while you hold Control (needs **Screen Recording**),
2. locates the chat area by image analysis and detects that new text appeared,
3. after you release, **clicks the send button** at the bottom-right corner of the window.

The WeChat window must be frontmost and fully on screen. If it is not, Voice Send cancels
and leaves the text for you to send. The layout detection is adapted from
[BiboyQG/WeChat-MCP](https://github.com/BiboyQG/WeChat-MCP) (MIT, see
`THIRD_PARTY_LICENSE_WeChat-MCP.txt`).

## When it will NOT send

Voice Send is deliberately conservative. It cancels and keeps your text when:

- the input box already contained a draft before you started speaking,
- you pressed any other key or clicked the mouse while holding,
- you switched app, window or conversation,
- you held Control for less than about half a second,
- WeType did not actually record (no microphone activity detected),
- a file upload is visibly in progress (Claude / ChatGPT / Feishu),
- the send button cannot be found uniquely.

There is **no limit on how long you can speak**. A pause while still holding Control is
fine; the session ends when you release the key.

## Requirements

- macOS 14.2 or later (uses CoreAudio per-process input state to detect WeType recording)
- WeChat Input Method (WeType) with its voice-input hotkey set to Left Control
- Xcode command line tools (`xcode-select --install`) to build

## Build and install

```bash
git clone https://github.com/Larryxu001/voice-send.git
cd voice-send
bash tests/runchecks.sh          # optional: 55 unit checks + per-app scenario matrix
bash build.sh                    # produces build/Voice Send.app
cp -R "build/Voice Send.app" ~/Applications/
open ~/Applications/"Voice Send.app"
```

Then grant these in **System Settings → Privacy & Security**:

1. **Accessibility**
2. **Input Monitoring**
3. **Screen Recording** (only needed for WeChat)

Restart Voice Send after granting. Enable the apps you want in its menu; WeChat is off by default.

### Keep permissions across rebuilds

An ad-hoc signed app gets a new identity on every build, so macOS silently invalidates the
permissions above (the switch still looks on, but does nothing). To avoid this:

```bash
bash make-signing-cert.sh        # creates a local self-signed code-signing certificate once
bash build.sh <printed SHA-1>
```

macOS may ask you to allow `codesign` to use the key; that prompt needs your login password.

## Diagnostics

Every attempt appends one line to `~/Library/Logs/VoiceSend/diagnostics.log`: app, result,
hold time, whether WeType recording was heard, time after release, text **length**, whether
the send button was found. **It never records any text from your chats.** The file is
cleared automatically above 2 MB.

If "sometimes it sends, sometimes it doesn't", this log tells you at which step it stopped.

## Known limitations

- Only tested with WeType on one machine; other input methods are not supported.
- Each app is matched by its real Accessibility structure, which can change when the app updates.
- Gemini and Muse are less tested than the others (see table).
- Browsers are not supported yet.

## Project layout

```
src/        Objective-C source (VoiceSend.m is the main program)
tests/      Simulation tests: unit checks, timing and per-app scenario matrix
docs/       Logo
build.sh    Builds the .app bundle
```

Simulated tests use fake Accessibility trees, so they prove the logic, not that an app's real
interface still matches. Real-machine checks are what the status table above is based on.

## License

MIT, see `LICENSE`. The WeChat layout detection includes code adapted from
BiboyQG/WeChat-MCP, MIT, see `THIRD_PARTY_LICENSE_WeChat-MCP.txt`.
