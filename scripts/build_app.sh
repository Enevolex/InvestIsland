#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
MACOS_DIR="$ROOT_DIR/macos"
BUILD_DIR="$ROOT_DIR/dist"
ASSETS_DIR="$ROOT_DIR/assets"
APP_NAME="InvestIsland"
BIN_PRODUCT="BorsaIsland"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "🔨 Building $APP_NAME (release)..."
cd "$MACOS_DIR"

SWIFT_FLAGS=(build -c release --product "$BIN_PRODUCT")
if [[ -n "${BORSA_SANDBOX_BUILD:-}" ]]; then
  export CLANG_MODULE_CACHE_PATH="/tmp/borsa-clang-cache"
  export SWIFTPM_MODULECACHE_OVERRIDE="/tmp/borsa-clang-cache"
  SWIFT_FLAGS+=(--disable-sandbox --cache-path /tmp/borsa-spm-cache --config-path /tmp/borsa-spm-config --security-path /tmp/borsa-spm-sec)
fi

swift "${SWIFT_FLAGS[@]}"

BIN_PATH="$MACOS_DIR/.build/release/$BIN_PRODUCT"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "❌ Binary not found at $BIN_PATH"
  exit 1
fi

echo "📦 Packaging $APP_BUNDLE..."
rm -rf "$BUILD_DIR/BorsaIsland.app" "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

if [[ -f "$ASSETS_DIR/AppIcon.icns" ]]; then
  cp "$ASSETS_DIR/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
fi
if [[ -f "$ASSETS_DIR/InvestIslandLogo.png" ]]; then
  cp "$ASSETS_DIR/InvestIslandLogo.png" "$APP_BUNDLE/Contents/Resources/InvestIslandLogo.png"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>tr</string>
    <key>CFBundleExecutable</key>
    <string>InvestIsland</string>
    <key>CFBundleIdentifier</key>
    <string>com.investisland.macos</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>InvestIsland</string>
    <key>CFBundleDisplayName</key>
    <string>InvestIsland</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.2.0</string>
    <key>CFBundleVersion</key>
    <string>3</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticTermination</key>
    <false/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true

echo "✅ Done! App bundle created at: $APP_BUNDLE"
echo "▶️  Run with: open \"$APP_BUNDLE\""
