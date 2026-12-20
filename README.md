# Voice Send

Hold your hotkey (**Left Control** by default, any single key you choose), speak, release — your dictated text is sent automatically. No Enter key, no mouse click.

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

Voice Send only reacts to the one hotkey you chose, so the second mode is never affected.

## Supported apps

Status below is what was actually observed on a real Mac (macOS, WeType), not just in simulation.

| App | How it sends | Real-machine status |
|---|---|---|
| Claude (desktop) | Presses the send button via Accessibility | Works, long dictation (20 s+) tested |
| ChatGPT / Codex (desktop) | Presses the send button | Works, 30 s dictation tested |
| Feishu / Lark (desktop) | Presses the send button | Works, 19 s dictation tested |
| WeChat (desktop) | System-level Return key (see below) | Works, 27 s dictation tested, also with existing text. **Off by default** |
| Gemini (desktop) | Presses the send button | Works (short dictation verified; long dictation not yet) |
| DeepSeek Harness | Presses the send button | Works with and without existing text/images; see notes |
| Muse | Presses the send button | Works (4 s dictation verified; long dictation not yet) |
| Browsers | — | **Not supported yet** (code exists but is not enabled) |

### WeChat is special

WeChat does not expose its input box or send button to Accessibility (re-checked on the tested version:
only the window buttons are visible). A Return key posted straight to the WeChat process is ignored, but a
system-level Return (CGEvent posted to the session event tap, flags 0) works. Voice Send therefore:

1. takes a screenshot of the WeChat window while you hold Control (needs **Screen Recording**),
2. locates the chat area by image analysis and detects that new text appeared,
3. after you release, presses **Return as a system-level key event** (flags cleared), twice, 0.7 s apart: freshly dictated text can still be uncommitted input-method text, and then the first Return only commits it. If the first Return already sent the message, the second one does nothing on the empty box. It first checks that WeChat is the frontmost app and cancels otherwise.

The WeChat window must be frontmost and visible (it is screenshotted while you hold Control). If it is not,
Voice Send cancels and leaves the text for you to send. When the box already has text, one click is made
in the empty area at the bottom of the input box so the caret is at the end. The layout detection is adapted from
[BiboyQG/WeChat-MCP](https://github.com/BiboyQG/WeChat-MCP) (MIT, see
`THIRD_PARTY_LICENSE_WeChat-MCP.txt`).

## When it will NOT send

Voice Send is deliberately conservative. It cancels and keeps your text when:

- nothing new was dictated (the box content did not change, e.g. you pasted something and pressed Control without speaking),
- you pressed any other key or clicked the mouse while holding,
- you switched app, window or conversation,
- you held Control for less than about half a second,
- WeType did not actually record (no microphone activity detected),
- a file upload or load is visibly still in progress,
- the send button cannot be found uniquely.

## Choosing the hotkey

Open the settings window, click the hotkey button and press **any single key** (a modifier such as Right Option or Fn, or an ordinary key such as F5). Combinations are not supported. "Reset" returns to Left Control. The key must be the same key you configured for dictation in your input method: the input method does the listening, Voice Send only watches the key.

## Text and attachments that are already there

You can paste a link or message first, or attach a file/image, and then dictate: whatever is in the box
is sent together with what you said. Voice Send remembers the box content when you press Control and
only sends if it changed after you spoke. An attachment that is ready (not uploading or loading) does
not block sending.

There is **no limit on how long you can speak**. A pause while still holding Control is
fine; the session ends when you release the key.

## Requirements

- macOS 14.2 or later (uses CoreAudio per-process input state to detect WeType recording)
- WeChat Input Method (WeType) with its voice-input hotkey set to Left Control
- Xcode command line tools (`xcode-select --install`) to build

## Download (Apple silicon, macOS 14.2+)

1. Download `VoiceSend-1.0.0-arm64.zip` from the [Releases page](https://github.com/Larryxu001/voice-send/releases), unzip it and move **Voice Send.app** to `Applications`.
2. The app is **not notarized** (no paid Apple developer account), so macOS blocks the first launch. Right-click the app → **Open** → **Open**, or go to System Settings → Privacy & Security → **Open Anyway**.
3. Grant the permissions it asks for in System Settings → Privacy & Security: **Accessibility**, **Input Monitoring**, and (WeChat only) **Screen Recording**. If a switch looks on but nothing works, remove the entry with "−", add the app again, and restart it.
4. In your input method, set the dictation key to the same key as in Voice Send (default: Left Control).
5. Open Voice Send from the menu bar and tick the apps you want. WeChat is off by default.

Every new version is ad-hoc signed, so macOS asks for the permissions again after an update. Optional: verify the download with `shasum -a 256 -c VoiceSend-1.0.0-arm64.zip.sha256`.

## Build from source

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
- DeepSeek Harness is an Electron app; Voice Send switches on its accessibility tree (`AXManualAccessibility`) the first time it is frontmost, otherwise the input box can read as empty.
- Gemini and Muse are less tested than the others (see table). Their attachment check only looks at the area around the text box, because their composers share a container with the whole conversation.
- If your Mac syncs the folder you build in (iCloud Desktop & Documents), `codesign` can fail with "resource fork, Finder information, or similar detritus not allowed". Build outside synced folders.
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
