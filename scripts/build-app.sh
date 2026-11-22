#!/bin/bash
# Builds Tapwise.app (with its widget extension) into ./build.
# Uses Xcode's toolchain: the Command Line Tools can't expand SwiftUI macros on the macOS 27 SDK.
set -euo pipefail
if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app ]; then export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer; fi
cd "$(dirname "$0")/.."
CONFIG="${1:-release}"
swift build -c "$CONFIG"
BIN_DIR=$(swift build -c "$CONFIG" --show-bin-path)
APP="build/Tapwise.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Tapwise" "$APP/Contents/MacOS/Tapwise"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ ! -f Resources/AppIcon.icns ]; then
  TMP=$(mktemp -d)
  swift scripts/make-icon.swift "$TMP/AppIcon.iconset"
  iconutil -c icns "$TMP/AppIcon.iconset" -o Resources/AppIcon.icns
  rm -rf "$TMP"
fi
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

# Widget + Control Center extension.
APPEX="$APP/Contents/PlugIns/TapwiseWidget.appex"
mkdir -p "$APPEX/Contents/MacOS"
cp "$BIN_DIR/TapwiseWidget" "$APPEX/Contents/MacOS/TapwiseWidget"
cp Resources/Widget/Info.plist "$APPEX/Contents/Info.plist"
if [ "$CONFIG" = "release" ]; then strip -x "$APP/Contents/MacOS/Tapwise" "$APPEX/Contents/MacOS/TapwiseWidget"; fi

# Sign with a stable local certificate so Accessibility and Screen Recording permissions
# survive rebuilds (run scripts/make-signing.sh once). Falls back to ad-hoc signing.
KC="$(pwd)/signing/tapwise.keychain-db"
if [ -f "$KC" ] && [ -f signing/keychain-password.txt ]; then
  security unlock-keychain -p "$(cat signing/keychain-password.txt)" "$KC"
  ID=$(security find-identity "$KC" | awk '/Tapwise Local Signing/ {print $2; exit}')
  codesign --force --keychain "$KC" --sign "$ID" --entitlements Resources/Widget/Widget.entitlements -i app.tapwise.Tapwise.Widget "$APPEX"
  codesign --force --keychain "$KC" --sign "$ID" -i app.tapwise.Tapwise "$APP"
  echo "Signed with Tapwise Local Signing"
else
  codesign --force --sign - --entitlements Resources/Widget/Widget.entitlements "$APPEX"
  codesign --force --sign - "$APP"
  echo "Warning: ad-hoc signed; permissions reset on every rebuild (run scripts/make-signing.sh once)"
fi
echo "Built $APP"
