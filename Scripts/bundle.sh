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
#
# Version: CFBundleShortVersionString is the VERSION file at the repo root.
# CFBundleVersion is the git commit count, read through the git-ops container
# (git does not run on the host); without docker it is a YYYYMMDDHHMM stamp.

set -euo pipefail

BUNDLE_ID="dev.steno.Steno"
APP_NAME="Steno"
MIN_MACOS="26.0"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${1:-$ROOT/dist}"
APP_DIR="$OUT_DIR/$APP_NAME.app"
CONTENTS="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

# Scripts/swift.sh owns the Xcode DEVELOPER_DIR pin.
echo "==> Building release binary"
"$ROOT/Scripts/swift.sh" build -c release --package-path "$ROOT"
BIN="$ROOT/.build/release/$APP_NAME"
if [[ ! -x "$BIN" ]]; then
    echo "error: release binary not found at $BIN" >&2
    exit 1
fi

VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
# The host's docker-github/repos tree is the container's /workspace/repos.
case "$ROOT" in
    */docker-github/repos/*) CONTAINER_ROOT="/workspace/repos/${ROOT#*/docker-github/repos/}" ;;
    *) CONTAINER_ROOT="/workspace/repos/Steno" ;;
esac
BUILD=""
if command -v docker >/dev/null 2>&1; then
    BUILD="$(docker exec -w "$CONTAINER_ROOT" my-git-workspace git rev-list --count HEAD 2>/dev/null || true)"
fi
if [[ "$BUILD" =~ ^[0-9]+$ ]]; then
    echo "==> Version $VERSION, build $BUILD (git commit count in $CONTAINER_ROOT)"
else
    BUILD="$(date +%Y%m%d%H%M)"
    echo "==> Version $VERSION, build $BUILD (timestamp; git commit count unavailable)"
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
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD</string>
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
