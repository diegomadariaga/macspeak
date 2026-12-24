# MacSpeak

[![Última release](https://img.shields.io/github/v/release/diegomadariaga/macspeak?label=release)](https://github.com/diegomadariaga/macspeak/releases/latest)
[![Fecha de publicación](https://img.shields.io/github/release-date/diegomadariaga/macspeak?label=publicada)](https://github.com/diegomadariaga/macspeak/releases)
[![Descargas](https://img.shields.io/github/downloads/diegomadariaga/macspeak/total?label=descargas)](https://github.com/diegomadariaga/macspeak/releases)

Utilidad nativa, rápida y ligera para la barra de estado de **macOS 26+** escrita en **Swift 6 + SwiftUI + AppKit**, que combina síntesis expresiva de **Texto a Audio (Gemini TTS)** en streaming y **Dictado local híbrido (Speech-to-Text)**.

[Read in English](README.md)

## Características principales

- **Panel rápido en la barra de estado (`NSStatusItem` + `NSPopover`)**: acceso instantáneo a **Dictado** y **Texto a Audio** sin ocupar espacio fijo en el Dock (`LSUIElement`), liberando la vista SwiftUI al cerrarse sin interrumpir audio ni dictados activos.
- **Atajos globales y Mini-HUD flotante**: atajos vía Carbon (`⌥⌘D` para dictar y `⌥⌘S` para leer el portapapeles) sin exigir permisos de Accesibilidad por defecto, más un mini-HUD flotante no activante opcional.
- **Gemini TTS en streaming (`TTSProvider`)**: streaming PCM de 24 kHz vía `streamGenerateContent?alt=sse` hacia `AVAudioEngine` + `AVAudioUnitTimePitch` (velocidad `0.5x–2.0x` sin alterar el timbre), catálogo de las 30 voces oficiales, perfiles de tono + dirección expresiva libre, división automática por párrafos para textos largos, caché en memoria para scrubbing/replay y exportación a `.wav` y `.m4a`.
- **Dictado híbrido de 3 motores (`STTProvider`)**:
  1. **Apple `SpeechAnalyzer` / `SpeechTranscriber` (macOS 26+)**: dictado en vivo inmediato sin descargas externas.
  2. **WhisperKit (CoreML sobre Apple Neural Engine)**: `whisper-large-v3-turbo`, `small` y `base`.
  3. **sherpa-onnx (ONNX Runtime)**: `Zipformer` streaming (ES/EN), `Moonshine` (ES/EN), `NVIDIA Parakeet TDT` y `SenseVoice`, con segmentación progresiva **Silero VAD**.
- **Gestor de modelos de Hugging Face y ahorro de RAM**: catálogo curado priorizando Español e Inglés con progreso real, cancelación, verificación SHA-256, almacenamiento en `~/Library/Application Support/MacSpeak/Models/` y descarga automática de RAM tras inactividad.
- **Seguridad nativa**: API Key de Gemini almacenada exclusivamente en el **Llavero de macOS (Keychain)** mediante `Security.framework`.

## Releases y descargas

Los binarios precompilados para Apple Silicon (`arm64`) y sus checksums SHA-256 se publican automáticamente en GitHub:

- **[Última release](https://github.com/diegomadariaga/macspeak/releases/latest)** — descarga el `MacSpeak-v*-arm64.zip` más reciente y su archivo `.sha256`.
- **[Todas las releases](https://github.com/diegomadariaga/macspeak/releases)** — consulta todas las versiones y notas de lanzamiento.
- **[Changelog](CHANGELOG.md)** — historial completo de cambios relevantes.

Tras descargar ambos archivos en la misma carpeta, puedes verificar el checksum, descomprimir y mover `MacSpeak.app` a `/Applications`:

```bash
shasum -a 256 -c MacSpeak-v*-arm64.zip.sha256
```

## Compilación y ejecución

Requisitos: **macOS 26+** (Apple Silicon recomendado) y **Xcode 26+ / Swift 6.2+**.

```bash
./scripts/setup_sherpa.sh   # Descarga librerías macOS arm64 de sherpa-onnx + onnxruntime (~15 MB)
./scripts/run_tests.sh      # Ejecuta la suite MacSpeakTests
./scripts/build_app.sh      # Genera dist/MacSpeak.app firmado (--install copia a /Applications)
```

## Licencia

Licencia Pública General de GNU v3.0 (GPL-3.0) — consulta [LICENSE](LICENSE).
