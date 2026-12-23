#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
VERSION="${SHERPA_ONNX_VERSION:-2.0.4}"
ARCH="$(uname -m)"
VENDOR_DIR="$PROJECT_DIR/.vendor/sherpa-onnx"
FORCE=false

for arg in "$@"; do
    case "$arg" in
        --force)
            FORCE=true
            ;;
        -h|--help)
            echo "Uso: $0 [--force]"
            echo "  Descarga sherpa-onnx v${VERSION} (STT + TTS) para macOS en .vendor/sherpa-onnx"
            exit 0
            ;;
        *)
            echo "Opción desconocida: $arg" >&2
            exit 1
            ;;
    esac
done

LIB_PATH="$VENDOR_DIR/lib/libsherpa-onnx-c-api.dylib"
has_tts_symbol() {
    [[ -f "$LIB_PATH" ]] && nm -gU "$LIB_PATH" 2>/dev/null | grep -q "SherpaOnnxCreateOfflineTts"
}

if [[ "$FORCE" != true ]] && has_tts_symbol; then
    echo "==> sherpa-onnx v${VERSION} (con soporte TTS) ya está instalado en $VENDOR_DIR"
    exit 0
fi

if [[ -f "$LIB_PATH" && "$FORCE" != true ]]; then
    echo "==> Se detectó una copia previa de sherpa-onnx sin soporte TTS. Actualizando..."
fi

if [[ "$ARCH" == "arm64" ]]; then
    ARCHIVE_NAME="sherpa-onnx-v${VERSION}-osx-arm64-shared-lib.tar.bz2"
else
    ARCHIVE_NAME="sherpa-onnx-v${VERSION}-osx-universal2-shared-lib.tar.bz2"
fi

URL="https://github.com/k2-fsa/sherpa-onnx/releases/download/v${VERSION}/${ARCHIVE_NAME}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "==> Descargando ${ARCHIVE_NAME}..."
curl -fL --progress-bar "$URL" -o "$TMP_DIR/$ARCHIVE_NAME"

echo "==> Extrayendo en $VENDOR_DIR..."
rm -rf "$VENDOR_DIR"
mkdir -p "$VENDOR_DIR"
tar -xjf "$TMP_DIR/$ARCHIVE_NAME" -C "$TMP_DIR"

EXTRACTED_DIR="$(find "$TMP_DIR" -maxdepth 1 -type d -name 'sherpa-onnx-*' | head -n 1)"
if [[ -z "$EXTRACTED_DIR" ]]; then
    echo "Error: no se encontró el directorio extraído de sherpa-onnx." >&2
    exit 1
fi

cp -R "$EXTRACTED_DIR/"* "$VENDOR_DIR/"
if ! has_tts_symbol; then
    echo "Error: la librería descargada no exporta SherpaOnnxCreateOfflineTts." >&2
    exit 1
fi
echo "==> sherpa-onnx v${VERSION} (STT + TTS) listo en $VENDOR_DIR"
ls -lh "$VENDOR_DIR/lib"
