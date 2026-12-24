# MacSpeak

[![Latest Release](https://img.shields.io/github/v/release/diegomadariaga/macspeak?label=release)](https://github.com/diegomadariaga/macspeak/releases/latest)
[![Release Date](https://img.shields.io/github/release-date/diegomadariaga/macspeak?label=released)](https://github.com/diegomadariaga/macspeak/releases)
[![Downloads](https://img.shields.io/github/downloads/diegomadariaga/macspeak/total?label=downloads)](https://github.com/diegomadariaga/macspeak/releases)

Native, fast, and lightweight **macOS 26+** menu bar utility written in **Swift 6 + SwiftUI + AppKit** combining **Gemini Text-to-Speech (TTS)** streaming and **hybrid local Speech-to-Text (STT)** dictation.

[Leer en Español](README.es.md)

## Features

- **Minimalist Menu Bar Popover (`NSStatusItem` + `NSPopover`)**: Instant access to **Dictation** and **Text to Speech** without cluttering the Dock (`LSUIElement`), tearing down its SwiftUI hierarchy on close while keeping playback and recording active in the background.
- **Global Shortcuts & Floating HUD**: Carbon global hotkeys (`⌥⌘D` to toggle dictation, `⌥⌘S` to speak clipboard aloud) with zero Accessibility permissions required by default, plus an optional non-activating floating mini-HUD.
- **Gemini TTS Streaming (`TTSProvider`)**: Low-latency 24 kHz linear PCM streaming via `streamGenerateContent?alt=sse` into `AVAudioEngine` + `AVAudioUnitTimePitch` (`0.5x–2.0x` pitch-preserving speed), all 30 official Gemini voices, quick tone presets + natural-language style instructions, automatic paragraph chunking for long texts, in-memory scrubbing/replay cache, and `.wav` / `.m4a` export.
- **Triple-Engine Local Dictation (`STTProvider`)**:
  1. **Apple `SpeechAnalyzer` / `SpeechTranscriber` (macOS 26+)**: Instant live dictation with zero external downloads.
  2. **WhisperKit (CoreML on Apple Neural Engine)**: `whisper-large-v3-turbo`, `small`, and `base`.
  3. **sherpa-onnx (ONNX Runtime)**: Real-time streaming `Zipformer` (ES/EN), `Moonshine` (ES/EN), `NVIDIA Parakeet TDT`, and `SenseVoice`, paired with **Silero VAD** for progressive utterance-by-utterance dictation.
- **Hugging Face Model Manager & RAM Auto-Unload**: Curated catalog prioritizing Spanish & English with real progress, cancellation, SHA-256 verification, atomic installs into `~/Library/Application Support/MacSpeak/Models/`, and configurable idle RAM unloading.
- **Security First**: Gemini API key stored exclusively in the **macOS Keychain** (`Security.framework`). Opt-in Accessibility auto-paste is only requested if enabled by the user.

## Releases & Download

Prebuilt Apple Silicon (`arm64`) binaries and SHA-256 checksums are published automatically on GitHub:

- **[Latest Release](https://github.com/diegomadariaga/macspeak/releases/latest)** — download the newest `MacSpeak-v*-arm64.zip` and `.sha256` checksum.
- **[All Releases](https://github.com/diegomadariaga/macspeak/releases)** — browse all versions and release notes.
- **[Changelog](CHANGELOG.md)** — full history of notable changes.

Verify the checksum after downloading (with both files in the same folder), unzip, and move `MacSpeak.app` to `/Applications`:

```bash
shasum -a 256 -c MacSpeak-v*-arm64.zip.sha256
```

## Build & Run

Requirements: **macOS 26+** (Apple Silicon recommended) and **Xcode 26+ / Swift 6.2+**.

```bash
./scripts/setup_sherpa.sh   # Downloads macOS arm64 sherpa-onnx + onnxruntime dylibs (~15 MB)
./scripts/run_tests.sh      # Runs Swift Testing suite
./scripts/build_app.sh      # Builds release dist/MacSpeak.app (use --install for /Applications)
```

## License

GNU General Public License v3.0 (GPL-3.0) — see [LICENSE](LICENSE).
