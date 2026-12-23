# Changelog

All notable changes to **MacSpeak** will be documented in this file.

## [1.1.0](https://github.com/diegomadariaga/macspeak/compare/v1.0.0...v1.1.0) (2026-12-23)


### Features

* add native macOS local TTS provider ([7652f5e](https://github.com/diegomadariaga/macspeak/commit/7652f5eef4fc2076a9ee4f95bbfe9de19adb0178))
* add native macOS local TTS provider ([6c18582](https://github.com/diegomadariaga/macspeak/commit/6c185822af822e5f32eafee1be175d1e43a59a24))
* initial MacSpeak v1.0.0 native macOS 26 TTS and hybrid STT menu bar app ([162470c](https://github.com/diegomadariaga/macspeak/commit/162470c0f240e7ec9fb728a663c4655aba557803))

## [1.0.0] - 2026-12-22

- Initial native macOS 26+ Swift 6 menu bar release with Gemini TTS streaming (`AVAudioEngine` + `AVAudioUnitTimePitch`, 30 voices, WAV/M4A export), macOS Keychain storage, triple-engine STT (`SpeechAnalyzer`, `WhisperKit` on ANE, `sherpa-onnx` with Silero VAD), Hugging Face model manager, Carbon global hotkeys, and non-activating floating dictation HUD.
