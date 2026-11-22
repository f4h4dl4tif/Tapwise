#!/bin/bash
# Builds an Apple silicon Tapwise.app and wraps it in a macOS installer package:
#   build/Tapwise-<version>.pkg  → installs /Applications/Tapwise.app
#
# Optional signing (needs Apple Developer ID certificates in your keychain):
#   APP_SIGN_ID="Developer ID Application: Name (TEAMID)" \
#   PKG_SIGN_ID="Developer ID Installer: Name (TEAMID)" ./scripts/make-installer.sh
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)
IDENTIFIER="app.tapwise.Tapwise"
WORK="build/pkg-work"
OUT="build/Tapwise-$VERSION.pkg"

./scripts/build-app.sh release

if [ -n "${APP_SIGN_ID:-}" ]; then
  codesign --force --options runtime --timestamp --sign "$APP_SIGN_ID" --entitlements Resources/Widget/Widget.entitlements build/Tapwise.app/Contents/PlugIns/TapwiseWidget.appex
  codesign --force --options runtime --timestamp --sign "$APP_SIGN_ID" build/Tapwise.app
fi

rm -rf "$WORK"
mkdir -p "$WORK/root/Applications" "$WORK/resources"
ditto build/Tapwise.app "$WORK/root/Applications/Tapwise.app"

# Make the bundle non-relocatable so the installer always writes to /Applications,
# even if another copy of Tapwise exists elsewhere on disk.
pkgbuild --analyze --root "$WORK/root" "$WORK/component.plist" >/dev/null
/usr/libexec/PlistBuddy -c "Add :0:BundleIsRelocatable bool false" "$WORK/component.plist"

pkgbuild \
  --root "$WORK/root" \
  --component-plist "$WORK/component.plist" \
  --identifier "$IDENTIFIER" \
  --version "$VERSION" \
  --install-location / \
  --scripts installer/scripts \
  "$WORK/Tapwise-component.pkg"

cp installer/resources/*.html "$WORK/resources/"
sed "s/__VERSION__/$VERSION/" installer/distribution.xml > "$WORK/distribution.xml"

SIGN_ARGS=()
if [ -n "${PKG_SIGN_ID:-}" ]; then SIGN_ARGS=(--sign "$PKG_SIGN_ID" --timestamp); fi

rm -f "$OUT"
productbuild \
  --distribution "$WORK/distribution.xml" \
  --resources "$WORK/resources" \
  --package-path "$WORK" \
  ${SIGN_ARGS[@]+"${SIGN_ARGS[@]}"} \
  "$OUT"

rm -rf "$WORK"
echo "Installer: $OUT ($(du -h "$OUT" | cut -f1))"
cp "installer/How to Install.txt" "build/How to Install.txt"
echo "Guide: build/How to Install.txt"
