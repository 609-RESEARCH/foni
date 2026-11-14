<p align="center">
  <img src="assets/app-icon.png" width="128" height="128" alt="foni app icon">
</p>

<h1 align="center">foni</h1>

<p align="center">Private dictation for the Mac. Hold a key, speak, release: your words appear in any app.<br>Speech recognition runs entirely on your Mac. Nothing you say ever leaves it.</p>

<p align="center">
  <a href="../../releases/latest/download/foni.dmg"><b>Download for macOS</b></a>
  &nbsp;·&nbsp;
  <code>brew install --cask 609-research/tap/foni</code>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/pill-listening-dark.png">
    <img src="assets/screenshots/pill-listening-light.png" width="420" alt="The foni pill while listening: an orange microphone and a live orange waveform">
  </picture>
</p>

- **Hold** <kbd>right ⌥</kbd> while you speak, **release** to insert the text where your cursor is.
- **Tap** it once to dictate hands-free, tap again to finish. <kbd>Esc</kbd> cancels.
- **French and English** (and 23 other European languages), detected automatically, sentence by sentence.
- **Fast:** 6 seconds of speech are transcribed in about 0.1 s on an M5, on the Neural Engine.
- **Optional clean-up** removes "um", "euh" and repetitions and fixes grammar, using Apple Intelligence, also on device.
- **Your words, your way:** a vocabulary list for names and jargon, and exact punctuation rules (French spacing, no final full stop…).

## Privacy and security

foni was built around one rule: **what you say stays on your Mac.** There is no account, no server, no analytics, no telemetry and no update check. After a one-time model download, foni works with Wi-Fi turned off.

### Where your data goes

| Data | What happens to it | Stored? |
| --- | --- | --- |
| **Your voice** | Captured only while the dictation key is down (macOS shows its orange microphone indicator). Kept in memory, transcribed on the Neural Engine, then discarded. | **Never.** Not written to disk, not sent anywhere. |
| **The transcript** | Optionally cleaned up by Apple's on-device language model, then inserted by pasting. Your previous clipboard is put back about 0.7 s later (unless you copied something new in between). The text is marked *transient* and *concealed*, so clipboard managers such as Maccy or Paste skip it. | **Never.** No history, no logs. |
| **Clean-up** (off by default) | Apple Intelligence's on-device model through the Foundation Models framework, which runs on your Mac only. If it is slow, fails, or changes your meaning too much, foni inserts the raw transcript instead. | No. |
| **Settings and vocabulary** | Saved in foni's preferences on your Mac. | Yes, locally: `~/Library/Preferences/app.foni.dictation.plist`. |
| **Network** | One thing only: downloading the speech model (about 650 MB) from Hugging Face ([`FluidInference/parakeet-ultra-coreml`](https://huggingface.co/FluidInference/parakeet-ultra-coreml)) on first launch. | The model, in `~/Library/Application Support/FluidAudio/Models`. |

### Permissions, and exactly what they are used for

| Permission | Why foni needs it | What foni does *not* do |
| --- | --- | --- |
| **Microphone** | To hear you while you hold the dictation key. | The microphone is off the rest of the time: the audio engine starts on key press and stops on release. |
| **Accessibility** | To notice the dictation key system-wide, and to send <kbd>⌘V</kbd> to insert the text. | foni only watches the dictation key. Other key presses are looked at **only while you are dictating**, and only their key code, to notice <kbd>Esc</kbd> or a shortcut such as <kbd>⌥E</kbd>. Keys are never recorded or stored. |

### Check it yourself

- **Read the code.** The whole app is about 2,300 lines of Swift in [`Sources/foni`](Sources/foni). The parts that touch your data are [`AudioRecorder.swift`](Sources/foni/AudioRecorder.swift), [`HotkeyMonitor.swift`](Sources/foni/HotkeyMonitor.swift), [`Paster.swift`](Sources/foni/Paster.swift) and [`TextPolisher.swift`](Sources/foni/TextPolisher.swift).
- **Watch the network.** Once the model is downloaded, a firewall such as Little Snitch or LuLu shows no connections from foni. Or turn Wi-Fi off and keep dictating.
- **Build it from source** (below) instead of downloading a binary.

### Signing

Releases are ad-hoc signed and not yet notarized, so macOS asks you to approve foni once (**System Settings → Privacy & Security → Open Anyway**). Each release has its own signature, so macOS asks you to turn on **Accessibility** again after an update. That is deliberate: a signature tied to the exact build means no other program can ever borrow foni's permissions. Each release publishes the DMG's SHA-256 checksum.

## Install

With [Homebrew](https://brew.sh):

```bash
brew install --cask 609-research/tap/foni
```

Homebrew 7 and later only load casks from taps you trust. If it asks, trust foni's cask once with `brew trust --cask 609-research/tap/foni`, then run the install again.

Or download [foni.dmg](../../releases/latest/download/foni.dmg) and drag foni into Applications. Requires **macOS 26 (Tahoe)** on **Apple Silicon**.

1. On first launch, approve foni in **System Settings → Privacy & Security → Open Anyway**.
2. In the welcome window, allow **Microphone** and turn on foni under **Accessibility**.
3. Wait for the one-time speech model download, then try it right there: hold <kbd>right ⌥</kbd>, speak, release.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/onboarding-dark.png">
    <img src="assets/screenshots/onboarding-light.png" width="480" alt="The welcome window: Microphone, Accessibility and Speech Model all checked, and a field to try dictation">
  </picture>
</p>

To update: `brew upgrade --cask foni`, or download the new DMG.

## Settings

<table>
  <tr>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/settings-general-dark.png">
        <img src="assets/screenshots/settings-general-light.png" alt="General: dictation key, microphone, open at login, permissions and speech model">
      </picture>
      <p align="center"><b>General</b>: dictation key (right ⌥, right ⌘ or Globe), microphone, open at login.</p>
    </td>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/settings-style-dark.png">
        <img src="assets/screenshots/settings-style-light.png" alt="Style: clean up dictation, style instructions and punctuation rules">
      </picture>
      <p align="center"><b>Style</b>: on-device clean-up, style instructions, exact punctuation rules.</p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/settings-vocabulary-dark.png">
        <img src="assets/screenshots/settings-vocabulary-light.png" alt="Vocabulary: words such as commit and GitHub with the ways they are misheard">
      </picture>
      <p align="center"><b>Vocabulary</b>: words foni should always write your way, and how they get misheard.</p>
    </td>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/settings-about-dark.png">
        <img src="assets/screenshots/settings-about-light.png" alt="About: version, credits and the 609 Research logo">
      </picture>
      <p align="center"><b>About</b>: version and credits.</p>
    </td>
  </tr>
</table>

## How it works

```mermaid
flowchart TB
    K["⌥ key down / up<br/><b>HotkeyMonitor</b> · CGEventTap"]
    C{{"<b>DictationController</b><br/>idle → recording → transcribing"}}
    M["Microphone, only while the key is down<br/><b>AudioRecorder</b> · AVAudioEngine → 16 kHz mono, in memory"]
    T["Speech recognition<br/><b>Transcriber</b> · Parakeet Ultra · Core ML · Neural Engine"]
    V["Vocabulary rules<br/><b>TextRules</b>"]
    P["Clean-up, optional<br/><b>TextPolisher</b> · Apple Foundation Models, on device"]
    R["Punctuation rules<br/><b>TextRules</b>"]
    X["Insert into the front app<br/><b>Paster</b> · clipboard + ⌘V, then restore"]
    O["Floating pill<br/><b>Overlay</b>"]
    HF[("Hugging Face<br/>one-time model download")]

    K --> C
    C -- "start / stop" --> M
    M -- "audio samples" --> C
    C -- "on release" --> T
    T --> V --> P --> R --> X
    C -. "state and input level" .-> O
    HF -. "first launch only" .-> T

    classDef local fill:#FF441915,stroke:#FF4419
    classDef net fill:none,stroke:#888,stroke-dasharray: 4 3
    class C,M,T,V,P,R,X local
    class HF net
```

Everything in orange happens on your Mac, in memory. The only dashed line to the outside is the one-time model download.

1. **Key down.** A Core Graphics event tap sees the dictation key go down and the controller starts the microphone. A tap shorter than 0.35 s locks recording on (hands-free); a longer hold stops when you release.
2. **Recording.** `AVAudioEngine` converts the microphone to 16 kHz mono and keeps the samples in memory. The input level drives the waveform in the pill.
3. **Transcription.** On release, the samples go to [Parakeet Ultra](https://huggingface.co/FluidInference/parakeet-ultra-coreml), a 0.6 B-parameter speech model (NVIDIA Parakeet TDT v3, post-trained), running through Core ML on the Neural Engine via [FluidAudio](https://github.com/FluidInference/FluidAudio). It detects the language itself. Silent or very short clips are skipped, so the model never invents text from silence.
4. **Text pipeline.** Vocabulary replacements fix known mis-hearings ("commis" → "commit"). If clean-up is on, Apple's on-device model removes fillers and fixes grammar, with a 4-second limit and checks that it didn't answer, translate or rewrite your text; otherwise the raw transcript is kept. Punctuation rules run last, so they always apply.
5. **Insert.** The text is put on the clipboard (marked transient), <kbd>⌘V</kbd> is sent to the frontmost app, and your previous clipboard comes back.

| File | Role |
| --- | --- |
| [`DictationController.swift`](Sources/foni/DictationController.swift) | The state machine tying everything together |
| [`HotkeyMonitor.swift`](Sources/foni/HotkeyMonitor.swift) | Global key watcher (CGEventTap) for the dictation key and Esc |
| [`AudioRecorder.swift`](Sources/foni/AudioRecorder.swift) | Microphone capture to 16 kHz mono, in memory |
| [`Transcriber.swift`](Sources/foni/Transcriber.swift) | Speech-to-text with Parakeet Ultra on Core ML |
| [`TextRules.swift`](Sources/foni/TextRules.swift) | Vocabulary replacements and punctuation rules |
| [`TextPolisher.swift`](Sources/foni/TextPolisher.swift) | Optional clean-up with Apple's on-device model |
| [`Paster.swift`](Sources/foni/Paster.swift) | Clipboard, ⌘V, clipboard restore |
| [`Overlay.swift`](Sources/foni/Overlay.swift) | The floating pill |
| [`SettingsWindow.swift`](Sources/foni/SettingsWindow.swift), [`SettingsView.swift`](Sources/foni/SettingsView.swift) | Settings window |
| [`OnboardingView.swift`](Sources/foni/OnboardingView.swift) | Welcome window |

foni is a native SwiftUI and AppKit app with one dependency (FluidAudio, built with only its speech recognition part). The app is about 7 MB (a 2.5 MB download).

## Build

Requires macOS 26 on Apple Silicon and Xcode 26.

```bash
scripts/build.sh install
```

This builds into `~/Library/Caches/foni-build`, copies foni to `/Applications` and launches it. Local builds are signed so that permissions survive rebuilds; see the comment in [`scripts/build.sh`](scripts/build.sh) for why releases are signed differently.

- `foni.app/Contents/MacOS/foni --transcribe recording.wav` transcribes a file from the command line.
- `foni.app/Contents/MacOS/foni --process "some text"` runs the text pipeline with your current settings.
- `swift scripts/make-icons.swift` redraws the app and menu bar icons from [`Resources/logo-source.svg`](Resources/logo-source.svg).

To publish a release, run `scripts/build-release.sh`. Attach `dist/foni.dmg` and its checksum to a GitHub release tagged `v<version>`, then copy `dist/foni.rb` to `Casks/` in [homebrew-tap](https://github.com/609-RESEARCH/homebrew-tap).

## Uninstall

```bash
brew uninstall --zap --cask foni
```

The speech model stays in `~/Library/Application Support/FluidAudio/Models/parakeet-ultra-coreml`, since other apps using the same engine can share it. Delete that folder to reclaim its 650 MB.

## License

GPL-3.0. See [`LICENSE`](LICENSE) and [`THIRD_PARTY_LICENSES`](THIRD_PARTY_LICENSES). The speech model is NVIDIA Parakeet TDT 0.6B v3 (CC BY 4.0), post-trained as Parakeet Ultra.

---

<p align="center">
  DESIGNED, CRAFTED<br>AND ENGINEERED BY
</p>
<p align="center">
  <a href="https://609-research.github.io">
    <img src="assets/609-research-logo.png" width="180" alt="609 Research">
  </a>
</p>
