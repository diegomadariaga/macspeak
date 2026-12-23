#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
VERSION="${SHERPA_ONNX_VERSION:-2.0.4}"
ARCH="$(uname -m)"
VENDOR_DIR="$PROJECT_DIR/.vendor/sherpa-onnx"

if [[ -f "$VENDOR_DIR/lib/libsherpa-onnx-c-api.dylib" ]]; then
    echo "==> sherpa-onnx v${VERSION} ya está instalado en $VENDOR_DIR"
    exit 0
fi

if [[ "$ARCH" == "arm64" ]]; then
    ARCHIVE_NAME="sherpa-onnx-v${VERSION}-osx-arm64-shared-no-tts-lib.tar.bz2"
else
    ARCHIVE_NAME="sherpa-onnx-v${VERSION}-osx-universal2-shared-no-tts-lib.tar.bz2"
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
echo "==> sherpa-onnx v${VERSION} listo en $VENDOR_DIR"
ls -lh "$VENDOR_DIR/lib"
