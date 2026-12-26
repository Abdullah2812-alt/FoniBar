#!/bin/bash
#
#  release.sh
#  FocusBar
#
#  Created by Yanda on 26/12/26.
#
#  Build Release lalu kemas jadi DMG di dist/.
#  Pemakaian: scripts/release.sh
#
set -euo pipefail
cd "$(dirname "$0")/.."

echo "▸ Generate project"
tuist generate --no-open > /dev/null

echo "▸ Build Release"
LOG=$(mktemp)
if ! xcodebuild -project FocusBar.xcodeproj -scheme FocusBar -configuration Release \
    -derivedDataPath build/release -destination 'platform=macOS' build > "$LOG" 2>&1; then
    grep -E "error:" "$LOG" | sort -u
    echo "✘ Build gagal. Log lengkap: $LOG"
    exit 1
fi
grep -E "warning:" "$LOG" | grep -v appintents | sort -u || true

APP="build/release/Build/Products/Release/Fonibar.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP/Contents/Info.plist")
codesign --verify --deep --strict "$APP"

echo "▸ Kemas DMG"
mkdir -p dist
DMG="dist/Fonibar-$VERSION.dmg"
STAGE=$(mktemp -d)
ditto "$APP" "$STAGE/Fonibar.app"
# Shortcut ke /Applications: cukup seret app ke sana.
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
if diskutil image create from --help > /dev/null 2>&1; then
    # macOS 27: hdiutil sudah deprecated, diganti `diskutil image`.
    if ! diskutil image create from --format UDZO --volumeName "Fonibar $VERSION" "$STAGE" "$DMG" > "$LOG" 2>&1; then
        cat "$LOG"
        exit 1
    fi
else
    hdiutil create -volname "Fonibar $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG" > /dev/null
fi
rm -rf "$STAGE"

echo "✔ Fonibar $VERSION ($BUILD)"
echo "  App: $APP"
echo "  DMG: $DMG ($(du -h "$DMG" | cut -f1))"
