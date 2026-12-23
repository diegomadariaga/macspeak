#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_NAME="MacSpeak"
EXEC_NAME="MacSpeakApp"
DIST_DIR="$PROJECT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
INSTALL_TO_APPLICATIONS=false
APP_VERSION="${VERSION:-1.0.0}"
BUILD_NUMBER="${BUILD_NUMBER:-}"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --install)
            INSTALL_TO_APPLICATIONS=true
            shift
            ;;
        --version)
            if [[ $# -lt 2 || -z "${2:-}" ]]; then
                echo "Error: --version requiere un valor (ej. --version 1.0.0)" >&2
                exit 1
            fi
            APP_VERSION="${2#v}"
            shift 2
            ;;
        --version=*)
            APP_VERSION="${1#*=}"
            APP_VERSION="${APP_VERSION#v}"
            shift
            ;;
        --build-number)
            if [[ $# -lt 2 || -z "${2:-}" ]]; then
                echo "Error: --build-number requiere un valor numérico" >&2
                exit 1
            fi
            BUILD_NUMBER="$2"
            shift 2
            ;;
        -h|--help)
            echo "Uso: $0 [--version X.Y.Z] [--build-number N] [--install]"
            echo "  Compila MacSpeak en modo release vía SwiftPM y genera dist/MacSpeak.app"
            exit 0
            ;;
        *)
            echo "Opción desconocida: $1" >&2
            exit 1
            ;;
    esac
done

if [[ ! "$APP_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+([.-][0-9A-Za-z.-]+)?$ ]]; then
    echo "Error: versión inválida '$APP_VERSION'. Usa formato SemVer (ej. 1.0.0)." >&2
    exit 1
fi

if [[ -z "$BUILD_NUMBER" ]]; then
    BASE_VER="${APP_VERSION%%[-+]*}"
    IFS='.' read -r V_MAJ V_MIN V_PAT <<< "$BASE_VER"
    if [[ "${V_MAJ:-}" =~ ^[0-9]+$ && "${V_MIN:-}" =~ ^[0-9]+$ && "${V_PAT:-}" =~ ^[0-9]+$ ]]; then
        BUILD_NUMBER="$((10#$V_MAJ * 10000 + 10#$V_MIN * 100 + 10#$V_PAT))"
    else
        BUILD_NUMBER="1"
    fi
fi

cd "$PROJECT_DIR"

echo "==> Compilando $APP_NAME en modo release (SwiftPM, macOS 26+, Swift 6)..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="$BIN_DIR/$EXEC_NAME"

if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: no se encontró el binario compilado en $BIN_PATH" >&2
    exit 1
fi

echo "==> Ensamblando bundle $APP_BUNDLE (v$APP_VERSION, build $BUILD_NUMBER)..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$EXEC_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$EXEC_NAME"

# Copiar resource bundles generados por SwiftPM (Localizable.xcstrings, etc.)
shopt -s nullglob
for bundle in "$BIN_DIR"/*.bundle; do
    cp -R "$bundle" "$APP_BUNDLE/Contents/Resources/"
done
shopt -u nullglob

# Copiar librerías nativas de sherpa-onnx + onnxruntime si están preparadas en .vendor
if [[ -d "$PROJECT_DIR/.vendor/sherpa-onnx/lib" ]]; then
    mkdir -p "$APP_BUNDLE/Contents/Frameworks"
    cp -f "$PROJECT_DIR/.vendor/sherpa-onnx/lib/"*.dylib "$APP_BUNDLE/Contents/Frameworks/" || true
fi

cp "$PROJECT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$APP_BUNDLE/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP_BUNDLE/Contents/Info.plist"

if [[ -f "$PROJECT_DIR/Resources/PrivacyInfo.xcprivacy" ]]; then
    cp "$PROJECT_DIR/Resources/PrivacyInfo.xcprivacy" "$APP_BUNDLE/Contents/Resources/PrivacyInfo.xcprivacy"
fi
if [[ -f "$PROJECT_DIR/Resources/AppIcon.icns" ]]; then
    cp "$PROJECT_DIR/Resources/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi
echo -n "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

echo "==> Firmando bundle ad-hoc (codesign)..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Verificando firma..."
codesign --verify --verbose=2 "$APP_BUNDLE"

echo "==> Bundle creado con éxito: $APP_BUNDLE"

if [[ "$INSTALL_TO_APPLICATIONS" == true ]]; then
    echo "==> Instalando en /Applications/${APP_NAME}.app..."
    rm -rf "/Applications/${APP_NAME}.app"
    cp -R "$APP_BUNDLE" "/Applications/${APP_NAME}.app"
    echo "==> Instalado en /Applications/${APP_NAME}.app"
fi
