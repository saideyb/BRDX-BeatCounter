#!/bin/bash
set -e

# BRDX BeatCounter — build script
# Compiles the Swift package, assembles a macOS .app bundle, and creates a .dmg.

cd "$(dirname "$0")"

APP_NAME="BRDX BeatCounter"
BIN_NAME="BRDXBeatCounter"
BUNDLE_ID="com.brdx.beatcounter"
VERSION="1.0.0"

BUILD_DIR="build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"
DMG_STAGE="$BUILD_DIR/dmg"
DMG_OUT="$BUILD_DIR/$APP_NAME-$VERSION.dmg"

echo "==> Cleaning build directory"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"

echo "==> Building Swift package (release)"
swift build -c release

echo "==> Generating icon"
mkdir -p "$BUILD_DIR/AppIcon.iconset"
swift scripts/make_icon.swift "$BUILD_DIR/AppIcon.iconset" > /dev/null
iconutil -c icns "$BUILD_DIR/AppIcon.iconset" -o Resources/AppIcon.icns
rm -rf "$BUILD_DIR/AppIcon.iconset"

echo "==> Assembling .app bundle"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"
cp ".build/release/$BIN_NAME" "$APP_DIR/Contents/MacOS/$BIN_NAME"
cp Resources/Info.plist "$APP_DIR/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP_DIR/Contents/Resources/AppIcon.icns"

# Ad-hoc code sign so Gatekeeper at least acknowledges it.
echo "==> Ad-hoc signing"
codesign --force --deep --sign - "$APP_DIR" 2>/dev/null || true

echo "==> Preparing DMG stage"
rm -rf "$DMG_STAGE"
mkdir -p "$DMG_STAGE"
cp -R "$APP_DIR" "$DMG_STAGE/"
ln -s /Applications "$DMG_STAGE/Applications"

echo "==> Creating DMG"
rm -f "$DMG_OUT"
hdiutil create -volname "$APP_NAME" \
    -srcfolder "$DMG_STAGE" \
    -ov -format UDZO \
    "$DMG_OUT" > /dev/null

echo ""
echo "✓ Done"
echo "  App:  $APP_DIR"
echo "  DMG:  $DMG_OUT"
