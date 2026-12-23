#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
VERSION="${1:-1.0.0}"

cd "$PROJECT_DIR"
./scripts/setup_sherpa.sh
./scripts/run_tests.sh
./scripts/build_app.sh --version "$VERSION"

ARCHIVE="$PROJECT_DIR/dist/MacSpeak-v${VERSION#v}-arm64.zip"
rm -f "$ARCHIVE" "$ARCHIVE.sha256"
ditto -c -k --sequesterRsrc --keepParent "$PROJECT_DIR/dist/MacSpeak.app" "$ARCHIVE"
shasum -a 256 "$ARCHIVE" > "$ARCHIVE.sha256"

echo "==> Release listo en: $ARCHIVE"
