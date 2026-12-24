<div align="center">

# MacSpeak

**Utilidad nativa, rápida y ligera en la barra de menú de macOS 26+ para Texto a Audio y Dictado local híbrido.**

Construida en **Swift 6 + SwiftUI + AppKit**, combinando **Gemini TTS** en streaming, **TTS neuronal local** y **dictado local de 3 motores**.

<p>
  <a href="README.md">English</a> · <strong>Español</strong>
</p>

<p>
  <a href="https://github.com/diegomadariaga/macspeak/releases/latest">
    <img src="https://img.shields.io/github/v/release/diegomadariaga/macspeak?style=flat-square&label=release&color=0A84FF" alt="Última release" />
  </a>
  <a href="https://github.com/diegomadariaga/macspeak/releases">
    <img src="https://img.shields.io/github/downloads/diegomadariaga/macspeak/total?style=flat-square&color=30D158" alt="Descargas" />
  </a>
  <img src="https://img.shields.io/badge/macOS-26%2B%20Apple%20Silicon-black?style=flat-square&logo=apple&logoColor=white" alt="macOS 26+ Apple Silicon" />
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?style=flat-square&logo=swift&logoColor=white" alt="Swift 6.2" />
  <a href="LICENSE">
    <img src="https://img.shields.io/github/license/diegomadariaga/macspeak?style=flat-square" alt="Licencia GPL-3.0" />
  </a>
</p>

<h3>
  <a href="https://github.com/diegomadariaga/macspeak/releases/latest/download/MacSpeak.dmg">⬇️ Descargar MacSpeak.dmg (Última versión)</a>
  &nbsp;·&nbsp;
  <a href="https://github.com/diegomadariaga/macspeak/releases">Todas las versiones</a>
  &nbsp;·&nbsp;
  <a href="CHANGELOG.md">Changelog</a>
</h3>

</div>

---

## Características principales

- **Panel rápido en la barra de estado (`NSStatusItem` + `NSPopover`)**: acceso instantáneo a **Dictado** y **Texto a Audio** sin ocupar espacio fijo en el Dock (`LSUIElement`), liberando la vista SwiftUI al cerrarse sin interrumpir audio ni dictados activos.
- **Atajos globales y Mini-HUD flotante**: atajos vía Carbon (`⌥⌘D` para dictar y `⌥⌘S` para leer el portapapeles) sin exigir permisos de Accesibilidad por defecto, más un mini-HUD flotante no activante opcional.
- **Gemini TTS en streaming y TTS neuronal local (`TTSProvider`)**: streaming PCM de 24 kHz vía `streamGenerateContent?alt=sse` hacia `AVAudioEngine` + `AVAudioUnitTimePitch` (velocidad `0.5x–2.0x` sin alterar el timbre), catálogo de las 30 voces oficiales, perfiles de tono + dirección expresiva libre, soporte local de TTS neuronal con **sherpa-onnx**, división automática por párrafos para textos largos, caché en memoria para scrubbing/replay y exportación a `.wav` y `.m4a`.
- **Dictado híbrido de 3 motores (`STTProvider`)**:
  1. **Apple `SpeechAnalyzer` / `SpeechTranscriber` (macOS 26+)**: dictado en vivo inmediato sin descargas externas.
  2. **WhisperKit (CoreML sobre Apple Neural Engine)**: `whisper-large-v3-turbo`, `small` y `base`.
  3. **sherpa-onnx (ONNX Runtime)**: `Zipformer` streaming (ES/EN), `Moonshine` (ES/EN), `NVIDIA Parakeet TDT` y `SenseVoice`, con segmentación progresiva **Silero VAD**.
- **Gestor de modelos de Hugging Face y ahorro de RAM**: catálogo curado priorizando Español e Inglés con progreso real, cancelación, verificación SHA-256, almacenamiento en `~/Library/Application Support/MacSpeak/Models/` y descarga automática de RAM tras inactividad.
- **Seguridad nativa**: API Key de Gemini almacenada exclusivamente en el **Llavero de macOS (Keychain)** mediante `Security.framework`.

---

## Requisitos

- **macOS 26+**
- **Apple Silicon** (`arm64`) recomendado
- Para compilar desde código fuente: **Xcode 26+ / Swift 6.2+**

---

## Instalación

### Opción 1: Descargar DMG (Recomendada)

1. Descarga el último **[MacSpeak.dmg](https://github.com/diegomadariaga/macspeak/releases/latest/download/MacSpeak.dmg)** desde [GitHub Releases](https://github.com/diegomadariaga/macspeak/releases).
2. Abre `MacSpeak.dmg` y arrastra **MacSpeak.app** a la carpeta **Aplicaciones**.
3. Abre **MacSpeak** desde Aplicaciones o Spotlight.

> [!NOTE]
> **Primera apertura (aviso de Gatekeeper):** MacSpeak usa firma *ad-hoc* y no está notarizada con cuenta de Apple Developer. Si macOS indica que no puede abrirse o que está dañada y debes trasladarla al basurero, quita el atributo de cuarentena desde Terminal:
>
> ```bash
> xattr -cr /Applications/MacSpeak.app
> ```
>
> Como alternativa, intenta abrirla una vez y luego ve a **Ajustes del Sistema → Privacidad y seguridad → Abrir igualmente**.

*(Opcional)* Verifica la integridad de la descarga con el archivo `MacSpeak.dmg.sha256` en la misma carpeta:

```bash
shasum -a 256 -c MacSpeak.dmg.sha256
```

### Opción 2: Compilar desde el código fuente

```bash
git clone https://github.com/diegomadariaga/macspeak.git
cd macspeak

# Descargar librerías macOS arm64 de sherpa-onnx + onnxruntime (~15 MB)
./scripts/setup_sherpa.sh

# Ejecutar la suite MacSpeakTests
./scripts/run_tests.sh

# Compilar dist/MacSpeak.app
./scripts/build_app.sh

# O compilar e instalar directamente en /Applications/MacSpeak.app
./scripts/build_app.sh --install
```

---

## Publicar versiones (Mantenedores)

Los releases se gestionan con **[Release Please](https://github.com/googleapis/release-please)** mediante [`.github/workflows/release.yml`](.github/workflows/release.yml):

1. Mergea tus PRs a `main` usando **Conventional Commits** (`feat:`, `fix:`, `perf:`, `refactor:`, o `BREAKING CHANGE:` / `type!:`).
2. Release Please abre y actualiza automáticamente un único **Release PR** (`chore(main): release X.Y.Z`) que acumula todos los cambios en `CHANGELOG.md` y calcula el siguiente SemVer.
3. Mientras ese PR siga abierto no se publica nada. Cuando decidas lanzar la versión, **mergea el Release PR**: GitHub Actions ejecutará las pruebas en `macos-26`, empaquetará `MacSpeak.dmg` y `MacSpeak.zip` con checksums SHA-256, los subirá al release borrador y lo publicará de forma atómica.
4. También puedes probar o empaquetar un release localmente con `./scripts/release.sh`:

```bash
# Probar todo localmente (tests + build release + DMG + ZIP) sin subir nada
./scripts/release.sh 1.1.0 --dry-run

# Release manual desde local (requiere `gh` CLI autenticado)
./scripts/release.sh 1.1.0
```

---

## Licencia

Licencia Pública General de GNU v3.0 (GPL-3.0) — consulta [LICENSE](LICENSE).
