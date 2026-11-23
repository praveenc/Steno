#!/usr/bin/env bash
#
# Package Steno as a macOS .app bundle with a fixed bundle identifier, signed
# so the Accessibility and Screen Recording grants survive a rebuild.
#
# Usage:
#   Scripts/bundle.sh [output-dir]
#
# Default output-dir is ./dist. The result is <output-dir>/Steno.app.
#
# Signing: macOS keys each privacy grant on the app's designated requirement.
# An ad-hoc signature's requirement is the binary's own hash, so every rebuild
# needs a fresh grant. A certificate's requirement is "this identifier, signed
# by this certificate", which every rebuild still meets. The script signs with
# the code-signing identity named by STENO_SIGNING_IDENTITY (default "Steno
# Local Signing", a self-signed certificate in the login keychain; see README,
# "Signing and Accessibility"), and falls back to ad-hoc when it is not there.

set -euo pipefail

# Build with Xcode's toolchain. SwiftUI's macros (@State, @Bindable, ...) are
# a compiler plugin, libSwiftUIMacros.dylib, that ships only inside Xcode; the
# standalone Command Line Tools do not carry it, so a bare `swift build` fails
# with "plugin for module SwiftUIMacros not found". Respect a caller-provided
# DEVELOPER_DIR (a different Xcode install), otherwise default to the standard
# location, and fail early with a clear message if that is not an Xcode.
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
if [[ ! -d "$DEVELOPER_DIR/Platforms/MacOSX.platform" ]]; then
    echo "error: DEVELOPER_DIR=$DEVELOPER_DIR is not an Xcode toolchain." >&2
    echo "       Steno needs Xcode (not just the Command Line Tools) to build." >&2
    echo "       Install Xcode, or point DEVELOPER_DIR at its Contents/Developer." >&2
    exit 1
fi

BUNDLE_ID="dev.steno.Steno"
APP_NAME="Steno"
MIN_MACOS="26.0"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${1:-$ROOT/dist}"
APP_DIR="$OUT_DIR/$APP_NAME.app"
CONTENTS="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

echo "==> Building release binary"
swift build -c release --package-path "$ROOT"
BIN="$ROOT/.build/release/$APP_NAME"
if [[ ! -x "$BIN" ]]; then
    echo "error: release binary not found at $BIN" >&2
    exit 1
fi

echo "==> Assembling $APP_DIR"
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN" "$MACOS_DIR/$APP_NAME"

ICON_SRC="$ROOT/Assets/AppIcon.icns"
if [[ -f "$ICON_SRC" ]]; then
    cp "$ICON_SRC" "$RESOURCES_DIR/AppIcon.icns"
else
    echo "warning: $ICON_SRC missing; run Scripts/make-icon.sh" >&2
fi

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>$MIN_MACOS</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSUIElement</key>
    <false/>
</dict>
</plist>
PLIST

IDENTITY="${STENO_SIGNING_IDENTITY:-Steno Local Signing}"
# No -v: a self-signed root is "not trusted" to the trust store, but codesign
# signs with it all the same, and -v would hide it.
if security find-identity -p codesigning | grep -qF "\"$IDENTITY\""; then
    echo "==> Signing with \"$IDENTITY\" (identifier $BUNDLE_ID)"
    codesign --force --sign "$IDENTITY" --identifier "$BUNDLE_ID" "$APP_DIR"
else
    echo "==> Signing ad-hoc (identifier $BUNDLE_ID); no \"$IDENTITY\" identity found"
    echo "    Each rebuild will need Accessibility and Screen Recording granted again."
    codesign --force --sign - --identifier "$BUNDLE_ID" "$APP_DIR"
fi
codesign --verify --verbose "$APP_DIR"

echo "==> Done: $APP_DIR"
echo "    Install by copying to /Applications, then grant Accessibility and Screen"
echo "    Recording once in System Settings > Privacy & Security."
