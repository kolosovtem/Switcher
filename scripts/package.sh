#!/bin/bash
# Собирает Switcher.app (universal: Apple Silicon + Intel) и zip для релиза. Запускать на macOS.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${1:-0.0.0-dev}"
BUILD="${GITHUB_RUN_NUMBER:-1}"

swift build -c release --arch arm64 --arch x86_64
BIN=".build/apple/Products/Release/Switcher"
[ -f "$BIN" ] || BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/Switcher"

APP="dist/Switcher.app"
rm -rf dist && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Switcher"
cp Sources/SwitcherCore/Resources/*.txt "$APP/Contents/Resources/"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Resources/Info.plist > "$APP/Contents/Info.plist"

# Иконка
ICONSET="dist/AppIcon.iconset"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s Resources/AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  d=$((s*2)); sips -z $d $d Resources/AppIcon-1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

# Ad-hoc подпись (без аккаунта Apple Developer). Для нотаризации подставьте свой Developer ID.
codesign --force --deep --options runtime --sign "${CODESIGN_IDENTITY:--}" "$APP"
codesign --verify --verbose "$APP"
lipo -info "$APP/Contents/MacOS/Switcher"

(cd dist && ditto -c -k --keepParent Switcher.app "Switcher-$VERSION.zip")
echo "Готово: dist/Switcher-$VERSION.zip"
