<div align="center">

# MacSpeak

**Native, fast, and lightweight macOS 26+ menu bar utility for Text-to-Speech and local hybrid Dictation.**

Built with **Swift 6 + SwiftUI + AppKit**, combining **Gemini TTS** streaming, **local neural TTS**, and **triple-engine local STT**.

<p>
  <strong>English</strong> · <a href="README.es.md">Español</a>
</p>

<p>
  <a href="https://github.com/diegomadariaga/macspeak/releases/latest">
    <img src="https://img.shields.io/github/v/release/diegomadariaga/macspeak?style=flat-square&label=release&color=0A84FF" alt="Latest Release" />
  </a>
  <a href="https://github.com/diegomadariaga/macspeak/releases">
    <img src="https://img.shields.io/github/downloads/diegomadariaga/macspeak/total?style=flat-square&color=30D158" alt="Downloads" />
  </a>
  <img src="https://img.shields.io/badge/macOS-26%2B%20Apple%20Silicon-black?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+ Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.2" />
  <a href="LICENSE">
    <img src="https://img.shields.io/github/license/diegomadariaga/macspeak?style=flat-square" alt="GPL-3.0 License" />
  </a>
</p>

<h3>
  <a href="https://github.com/diegomadariaga/macspeak/releases/latest/download/MacSpeak.dmg">⬇️ Download MacSpeak.dmg (Latest)</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/diegomadariaga/macspeak/releases">All Releases</a>
  &nbsp;·&nbsp;
  <a href="CHANGELOG.md">Changelog</a>
</h3>

</div>

---

## Features

- **Minimalist Menu Bar Popover (`NSStatusItem` + `NSPopover`)**: Instant access to **Dictation** and **Text to Speech** without cluttering the Dock (`LSUIElement`), tearing down its SwiftUI hierarchy on close while keeping playback and recording active in the background.
- **Global Shortcuts & Floating HUD**: Carbon global hotkeys (`⌥⌘D` to toggle dictation, `⌥⌘S` to speak clipboard aloud) with zero Accessibility permissions required by default, plus an optional non-activating floating mini-HUD.
- **Gemini TTS Streaming & Local Neural TTS (`TTSProvider`)**: Low-latency 24 kHz linear PCM streaming via `streamGenerateContent?alt=sse` into `AVAudioEngine` + `AVAudioUnitTimePitch` (`0.5x–2.0x` pitch-preserving speed), all 30 official Gemini voices, quick tone presets + natural-language style instructions, local **sherpa-onnx** neural TTS support, automatic paragraph chunking for long texts, in-memory scrubbing/replay cache, and `.wav` / `.m4a` export.
- **Triple-Engine Local Dictation (`STTProvider`)**:
  1. **Apple `SpeechAnalyzer` / `SpeechTranscriber` (macOS 26+)**: Instant live dictation with zero external downloads.
  2. **WhisperKit (CoreML on Apple Neural Engine)**: `whisper-large-v3-turbo`, `small`, and `base`.
  3. **sherpa-onnx (ONNX Runtime)**: Real-time streaming `Zipformer` (ES/EN), `Moonshine` (ES/EN), `NVIDIA Parakeet TDT`, and `SenseVoice`, paired with **Silero VAD** for progressive utterance-by-utterance dictation.
- **Hugging Face Model Manager & RAM Auto-Unload**: Curated catalog prioritizing Spanish & English with real progress, cancellation, SHA-256 verification, atomic installs into `~/Library/Application Support/MacSpeak/Models/`, and configurable idle RAM unloading.
- **Security First**: Gemini API key stored exclusively in the **macOS Keychain** (`Security.framework`). Opt-in Accessibility auto-paste is only requested if enabled by the user.

---

## Requirements

- **macOS 26+**
- **Apple Silicon** (`arm64`) recommended
- For building from source: **Xcode 26+ / Swift 6.2+**

---

## Installation

### Option 1: Download DMG (Recommended)

1. Download the latest **[MacSpeak.dmg](https://github.com/diegomadariaga/macspeak/releases/latest/download/MacSpeak.dmg)** from [GitHub Releases](https://github.com/diegomadariaga/macspeak/releases).
2. Open `MacSpeak.dmg` and drag **MacSpeak.app** into your **Applications** folder.
3. Launch **MacSpeak** from Applications or Spotlight.

> [!NOTE]
> **First-time launch (Gatekeeper notice):** MacSpeak is currently ad-hoc signed and not notarized with an Apple Developer ID. If macOS says the app cannot be opened or is damaged and should be moved to the Trash, clear the quarantine attribute in Terminal:
>
> ```bash
> xattr -cr /Applications/MacSpeak.app
> ```
>
> Alternatively, try opening the app once and then go to **System Settings → Privacy & Security → Open Anyway**.

*(Optional)* Verify the download integrity using the accompanying `MacSpeak.dmg.sha256` file:

```bash
shasum -a 256 -c MacSpeak.dmg.sha256
```

### Option 2: Build from Source

```bash
git clone https://github.com/diegomadariaga/macspeak.git
cd macspeak

# Download macOS arm64 sherpa-onnx + onnxruntime dylibs (~15 MB)
./scripts/setup_sherpa.sh

# Run Swift Testing suite
./scripts/run_tests.sh

# Build release dist/MacSpeak.app
./scripts/build_app.sh

# Or build and install directly into /Applications/MacSpeak.app
./scripts/build_app.sh --install
```

---

## Releasing (Maintainers)

Releases are managed with **[Release Please](https://github.com/googleapis/release-please)** via [`.github/workflows/release.yml`](.github/workflows/release.yml):

1. Merge PRs into `main` using **Conventional Commits** (`feat:`, `fix:`, `perf:`, `refactor:`, or `BREAKING CHANGE:` / `type!:`).
2. Release Please automatically opens and updates a single **Release PR** (`chore(main): release X.Y.Z`) that batches changes into `CHANGELOG.md` and computes the next SemVer version.
3. Nothing is published while that PR remains open. When you merge the Release PR, GitHub Actions runs tests on `macos-26`, packages `MacSpeak.dmg` and `MacSpeak.zip` with SHA-256 checksums, attaches them to the draft release, and publishes it atomically.
4. You can also test or package a release locally with `./scripts/release.sh`:

```bash
# Test everything locally (tests + release build + DMG + ZIP) without pushing
./scripts/release.sh 1.1.0 --dry-run

# Manual local release (requires authenticated `gh` CLI)
./scripts/release.sh 1.1.0
```

---

## License

GNU General Public License v3.0 (GPL-3.0) — see [LICENSE](LICENSE).
