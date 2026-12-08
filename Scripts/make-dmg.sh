#!/usr/bin/env bash
#
# Wrap a built Steno.app in a compressed, drag-to-install disk image.
#
# Usage:
#   Scripts/make-dmg.sh [app-path] [dmg-path]
#
# Defaults: dist/Steno.app and dist/Steno-<VERSION>.dmg. Run Scripts/bundle.sh
# first. The image holds the app and an /Applications link, so users drag one
# onto the other. With STENO_SIGNING_IDENTITY set to a Developer ID identity,
# the image is signed too (notarization happens in the release workflow).

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
APP="${1:-$ROOT/dist/Steno.app}"
DMG="${2:-$ROOT/dist/Steno-$VERSION.dmg}"

if [[ ! -d "$APP" ]]; then
    echo "error: $APP not found; run Scripts/bundle.sh first" >&2
    exit 1
fi

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

echo "==> Creating $DMG"
rm -f "$DMG"
hdiutil create -volname "Steno $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov "$DMG"

IDENTITY="${STENO_SIGNING_IDENTITY:-}"
if [[ "$IDENTITY" == "Developer ID Application"* ]]; then
    echo "==> Signing the disk image with \"$IDENTITY\""
    codesign --force --sign "$IDENTITY" --timestamp "$DMG"
fi

hdiutil verify "$DMG"
echo "==> Done: $DMG"
