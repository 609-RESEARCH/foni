<p align="center">
  <img src="assets/app-icon.png" width="128" height="128" alt="foni app icon">
</p>

<h1 align="center">foni</h1>

<p align="center">Private dictation for the Mac. Hold a key, speak, release: your words appear in any app.<br>Everything runs on your Mac. Nothing you say leaves it.</p>

<p align="center">
  <a href="../../releases/latest/download/foni.dmg"><b>Download for macOS</b></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/pill-listening-dark.png">
    <img src="assets/screenshots/pill-listening-light.png" width="420" alt="The foni pill while listening: an orange microphone and a live waveform">
  </picture>
</p>

- **Hold** <kbd>right ⌥</kbd> to dictate, or **tap** it for hands-free. <kbd>Esc</kbd> cancels.
- **French, English** and 23 other European languages, detected automatically.
- **Fast:** 6 s of speech transcribed in about 0.1 s on the Neural Engine.
- **Writing styles per app:** Formal, Casual, Very casual or Excited, picked automatically for messages, work chat, email and everything else.
- **Optional clean-up** of fillers and grammar with Apple Intelligence, on device.
- **Vocabulary** for names and jargon.

## Privacy

No account, no server, no analytics, no telemetry. After a one-time model download, foni works offline.

| What | How foni handles it |
| --- | --- |
| **Voice** | Recorded only while the key is down, kept in memory, then discarded. Never written to disk. |
| **Text** | Pasted into your app, then your clipboard is restored. Marked so clipboard managers skip it. No history, no logs. |
| **Clean-up** | Off by default. Apple's on-device model; falls back to the raw text if it fails or changes your meaning. |
| **Network** | Only the speech model download (650 MB, from [Hugging Face](https://huggingface.co/FluidInference/parakeet-ultra-coreml)) on first launch. |
| **Microphone** | On only while you dictate. |
| **Accessibility** | To detect the dictation key and paste. Other keys are checked only while dictating, to catch <kbd>Esc</kbd>, and never stored. |

## Install

```bash
brew install --cask 609-research/tap/foni
```

Or download [foni.dmg](../../releases/latest/download/foni.dmg). Requires macOS 26 on Apple Silicon. If Homebrew asks, run `brew trust --cask 609-research/tap/foni` first.

1. Approve foni in **System Settings → Privacy & Security → Open Anyway** (it isn't notarized yet).
2. Allow **Microphone** and **Accessibility** in the welcome window, and let the model download.
3. Hold <kbd>right ⌥</kbd>, speak, release.

Releases are signed with 609 Research's own certificate, so permissions carry over between updates and no other app can claim them. If you installed 0.2.0 or earlier and Accessibility shows as on but foni says it's off, remove foni from the Accessibility list with − and add it again (once).

## Settings

<table>
  <tr>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/settings-general-dark.png">
        <img src="assets/screenshots/settings-general-light.png" alt="General settings: dictation key, microphone, open at login, permissions and speech model">
      </picture>
    </td>
    <td width="50%">
      <picture>
        <source media="(prefers-color-scheme: dark)" srcset="assets/screenshots/settings-style-dark.png">
        <img src="assets/screenshots/settings-style-light.png" alt="Style settings: a writing style for personal messages, work messages, email and other apps, with a preview of each">
      </picture>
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

Everything in orange runs on your Mac, in memory. Speech recognition uses [Parakeet Ultra](https://huggingface.co/FluidInference/parakeet-ultra-coreml) (based on NVIDIA Parakeet TDT 0.6B v3) through [FluidAudio](https://github.com/FluidInference/FluidAudio), foni's only dependency.

## Build

```bash
scripts/build.sh install          # build, copy to /Applications and launch
scripts/build-release.sh          # dist/foni.dmg, checksum and Homebrew cask
```

Requires Xcode 26. `swift scripts/make-icons.swift` redraws the icons from [`Resources/logo-source.svg`](Resources/logo-source.svg).

## License

GPL-3.0. See [`LICENSE`](LICENSE) and [`THIRD_PARTY_LICENSES`](THIRD_PARTY_LICENSES).

---

<p align="center">
  DESIGNED, CRAFTED<br>AND ENGINEERED BY
</p>
<p align="center">
  <a href="https://609-research.github.io">
    <img src="assets/609-research-logo.png" width="180" alt="609 Research">
  </a>
</p>
