#!/usr/bin/env bash
#
# Package Steno as a macOS .app bundle with a fixed bundle identifier and a
# stable ad-hoc signature, so the one-time Accessibility grant is tied to a
# consistent identity.
#
# Usage:
#   Scripts/bundle.sh [output-dir]
#
# Default output-dir is ./dist. The result is <output-dir>/Steno.app.
#
# Note on stability: an ad-hoc signature ("codesign --sign -") is derived from
# the binary contents, so the code signature changes whenever the executable is
# rebuilt. macOS keys the Accessibility grant on that signature, so a rebuild
# can drop the grant and require re-approval in System Settings. Using a fixed
# bundle identifier (below) keeps the app one stable entry in the Accessibility
# list rather than many, which is why we always ship a single installed bundle.
# For a grant that survives rebuilds, sign with a self-signed or Developer ID
# certificate instead of ad-hoc (see README, "Signing and Accessibility").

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

echo "==> Signing (ad-hoc, identifier $BUNDLE_ID)"
codesign --force --sign - --identifier "$BUNDLE_ID" "$APP_DIR"
codesign --verify --verbose "$APP_DIR"

echo "==> Done: $APP_DIR"
echo "    Install by copying to /Applications, then grant Accessibility once in"
echo "    System Settings > Privacy & Security > Accessibility."
