#!/bin/bash
# Builds Filee (Release) and packages a classic drag-to-Applications DMG with a
# SwiftUI-rendered Liquid Glass background and Finder drag guidance.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [ -z "${XCODEGEN:-}" ]; then
  if [ -x /Users/libiao/.local/share/xcodegen/bin/xcodegen ]; then
    XCODEGEN=/Users/libiao/.local/share/xcodegen/bin/xcodegen
  else
    XCODEGEN="$(command -v xcodegen || echo xcodegen)"
  fi
fi
DERIVED="$ROOT/build/DerivedData"
DIST="$ROOT/dist"
PRODUCTS="$DERIVED/Build/Products/Release"
APP="$PRODUCTS/Filee.app"
STAGE="$DIST/dmg-root"
RW_DMG="$DIST/Filee-rw.dmg"
DMG="$DIST/Filee-Installer.dmg"
VOL_NAME="Filee"
MOUNT_POINT="/Volumes/$VOL_NAME"

echo "==> Generating app icon assets"
swift "$ROOT/Scripts/GenerateAssets.swift" >/dev/null

echo "==> Generating Xcode project"
"$XCODEGEN" generate >/dev/null

echo "==> Building Filee (Release, macOS)"
xcodebuild -project Filee.xcodeproj -scheme Filee \
  -destination 'platform=macOS' -configuration Release \
  -derivedDataPath "$DERIVED" CODE_SIGNING_ALLOWED=NO build \
  | grep -E "error:|BUILD" || true
test -d "$APP"

echo "==> Ad-hoc signing Filee.app"
codesign --force --deep -s - "$APP"

echo "==> Rendering SwiftUI DMG background"
BG_TOOL="$DERIVED/render-dmg-bg"
mkdir -p "$DIST/dmg-assets"
swiftc -O -parse-as-library "$ROOT/Scripts/DMGBackground.swift" \
  -o "$BG_TOOL" -framework SwiftUI -framework AppKit
"$BG_TOOL" "$DIST/dmg-assets/background.png"

echo "==> Staging DMG contents"
rm -rf "$STAGE" "$RW_DMG" "$DMG"
mkdir -p "$STAGE/.background"
ditto "$APP" "$STAGE/Filee.app"
ln -s /Applications "$STAGE/Applications"
cp "$DIST/dmg-assets/background.png" "$STAGE/.background/background.png"

echo "==> Creating writable disk image"
hdiutil create -volname "$VOL_NAME" -srcfolder "$STAGE" -ov -format UDRW "$RW_DMG" >/dev/null

# Detach any stale mount of the same volume name
if [ -d "$MOUNT_POINT" ]; then
  hdiutil detach "$MOUNT_POINT" >/dev/null 2>&1 || true
fi
hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG" >/dev/null
sleep 2

echo "==> Configuring Finder window (icon layout + drag guidance background)"
osascript <<'APPLESCRIPT'
tell application "Finder"
  tell disk "Filee"
    open
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set pathbar visible of container window to false
    set the bounds of container window to {200, 200, 860, 620}
    set viewOptions to the icon view options of container window
    set arrangement of viewOptions to not arranged
    set icon size of viewOptions to 112
    set text size of viewOptions to 13
    set background picture of viewOptions to file ".background:background.png"
    set position of item "Filee.app" of container window to {168, 200}
    set position of item "Applications" of container window to {492, 200}
    update without registering applications
    delay 1
    close
  end tell
end tell
APPLESCRIPT

echo "==> Applying volume icon"
cp "$ROOT/build/Generated/FileeIcon.icns" "$MOUNT_POINT/.VolumeIcon.icns"
chmod 644 "$MOUNT_POINT/.VolumeIcon.icns"
if command -v SetFile >/dev/null 2>&1; then
  SetFile -a C "$MOUNT_POINT" || true
elif [ -x /Applications/Xcode.app/Contents/Developer/usr/bin/SetFile ]; then
  /Applications/Xcode.app/Contents/Developer/usr/bin/SetFile -a C "$MOUNT_POINT" || true
fi
sync
sleep 1

echo "==> Finalizing compressed DMG"
hdiutil detach "$MOUNT_POINT" >/dev/null
hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG" >/dev/null
rm -f "$RW_DMG"
rm -rf "$STAGE"
codesign --force -s - "$DMG"

echo "==> Done: $DMG"
ls -lh "$DMG"
