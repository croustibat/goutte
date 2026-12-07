#!/bin/bash
# Compile, teste, signe, installe dans Applications et lance Goutte.   ./script/build_and_run.sh [--build-only]
set -euo pipefail
cd "$(dirname "$0")/.."
BUILD="$HOME/Library/Caches/Goutte/Build"
APP="$BUILD/Build/Products/Release/Goutte.app"
INSTALLED=/Applications/Goutte.app

xcodegen generate --quiet
mkdir -p .build
if ! xcodebuild -project Goutte.xcodeproj -scheme Goutte -configuration Release \
    -derivedDataPath "$BUILD" -destination 'platform=macOS,arch=arm64' \
    CODE_SIGN_IDENTITY=- build test > .build/build.log 2>&1; then
    grep -E "error:|✘|failed" .build/build.log || tail -60 .build/build.log
    exit 1
fi
grep -E "Test run with" .build/build.log

# Identité stable : les autorisations macOS survivent aux recompilations.
IDENTITY=$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development: [^"]*\)".*/\1/p' | head -1)
codesign --force --deep --sign "${IDENTITY:--}" "$APP"
echo "✓ $APP"

[ "${1:-}" = "--build-only" ] && exit 0
pkill -x Goutte && sleep 0.5 || true
rm -rf "$INSTALLED"
ditto "$APP" "$INSTALLED"
open "$INSTALLED"
