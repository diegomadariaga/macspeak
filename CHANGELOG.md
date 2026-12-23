# Changelog

All notable changes to **MacSpeak** will be documented in this file.

## [1.1.0](https://github.com/diegomadariaga/macspeak/compare/v1.0.0...v1.1.0) (2026-12-23)


### Features

* initial MacSpeak release under GNU GPL v3.0 ([80ef70d](https://github.com/diegomadariaga/macspeak/commit/80ef70d973b8f564aa1979ab809b897f20a473fe))
* **tts:** add local sherpa-onnx neural TTS support ([8c6d879](https://github.com/diegomadariaga/macspeak/commit/8c6d8794bf35a5af28c1f7fe24b1ae23c94d2b47))
* **tts:** add local sherpa-onnx neural TTS support ([5f488e9](https://github.com/diegomadariaga/macspeak/commit/5f488e97a7dc67644c310291267da9bf3f5037a6))

## [1.0.0] - 2026-12-22

- Initial native macOS 26+ Swift 6 menu bar release with Gemini TTS streaming (`AVAudioEngine` + `AVAudioUnitTimePitch`, 30 voices, WAV/M4A export), macOS Keychain storage, triple-engine STT (`SpeechAnalyzer`, `WhisperKit` on ANE, `sherpa-onnx` with Silero VAD), Hugging Face model manager, Carbon global hotkeys, and non-activating floating dictation HUD.
