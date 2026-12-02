#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
ASSETS_DIR="$ROOT_DIR/assets"
APP_NAME="InvestIsland"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
DMG_FINAL="$DIST_DIR/InvestIsland-Installer.dmg"
DMG_TEMP="/tmp/InvestIsland-rw.dmg"
STAGING_DIR="/tmp/InvestIsland-dmg-staging"
VOL_NAME="InvestIsland Kurulum"

if [[ ! -d "$APP_BUNDLE" ]]; then
  echo "❌ $APP_BUNDLE not found. Run scripts/build_app.sh first."
  exit 1
fi

echo "🎨 Preparing custom DMG staging directory..."
rm -rf "$STAGING_DIR" "$DMG_TEMP" "$DMG_FINAL"
mkdir -p "$STAGING_DIR/.background"

cp -R "$APP_BUNDLE" "$STAGING_DIR/$APP_NAME.app"
ln -s /Applications "$STAGING_DIR/Applications"

if [[ -f "$ASSETS_DIR/dmg_background.png" ]]; then
  cp "$ASSETS_DIR/dmg_background.png" "$STAGING_DIR/.background/dmg_background.png"
fi
if [[ -f "$ASSETS_DIR/AppIcon.icns" ]]; then
  cp "$ASSETS_DIR/AppIcon.icns" "$STAGING_DIR/.VolumeIcon.icns"
fi

echo "💿 Creating writable DMG image..."
hdiutil create \
  -srcfolder "$STAGING_DIR" \
  -volname "$VOL_NAME" \
  -fs HFS+ \
  -fsargs "-c c=64,a=16,e=16" \
  -format UDRW \
  -size 48m \
  "$DMG_TEMP" >/dev/null

echo "🪄 Configuring Finder installer window design..."
MOUNT_OUT="$(hdiutil attach -readwrite -noverify -noautoopen "$DMG_TEMP")"
DEVICE="$(echo "$MOUNT_OUT" | awk '/^\/dev\// {print $1; exit}')"
MOUNT_DIR="/Volumes/$VOL_NAME"

# Try Finder AppleScript styling (icon positions, background artwork, window bounds)
osascript << EOF || echo "⚠️  Finder layout styling skipped (headless/restricted session), DMG still valid."
tell application "Finder"
    tell disk "$VOL_NAME"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {280, 200, 880, 580}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 116
        set text size of viewOptions to 13
        set background picture of viewOptions to file ".background:dmg_background.png"
        set position of item "$APP_NAME.app" of container window to {170, 212}
        set position of item "Applications" of container window to {430, 212}
        close
        open
        update without registering applications
        delay 1
        close
    end tell
end tell
EOF

# Set custom volume icon flag if SetFile is available
if command -v SetFile >/dev/null 2>&1; then
  SetFile -a C "$MOUNT_DIR" >/dev/null 2>&1 || true
fi

sync
hdiutil detach "$DEVICE" >/dev/null

echo "🗜️  Compressing final DMG..."
hdiutil convert "$DMG_TEMP" -format UDZO -imagekey zlib-level=9 -o "$DMG_FINAL" >/dev/null

rm -rf "$STAGING_DIR" "$DMG_TEMP"
echo "✅ Installer created: $DMG_FINAL"
ls -lh "$DMG_FINAL"
