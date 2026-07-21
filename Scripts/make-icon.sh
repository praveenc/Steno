#!/usr/bin/env bash
#
# Generate Assets/AppIcon.icns from Assets/AppIcon.svg.
#
# Reproducible on any build host with rsvg-convert (brew install librsvg) and
# iconutil (ships with macOS). The resulting AppIcon.icns is committed, so
# bundle.sh itself needs no extra tools; re-run this only when the SVG changes.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SVG="$ROOT/Assets/AppIcon.svg"
ICONSET="$ROOT/Assets/AppIcon.iconset"
OUT="$ROOT/Assets/AppIcon.icns"

command -v rsvg-convert >/dev/null || { echo "error: rsvg-convert not found (brew install librsvg)" >&2; exit 1; }
command -v iconutil >/dev/null || { echo "error: iconutil not found" >&2; exit 1; }
[[ -f "$SVG" ]] || { echo "error: $SVG missing" >&2; exit 1; }

rm -rf "$ICONSET"
mkdir -p "$ICONSET"

render() { rsvg-convert -w "$1" -h "$1" "$SVG" -o "$ICONSET/$2"; }
render 16   icon_16x16.png
render 32   icon_16x16@2x.png
render 32   icon_32x32.png
render 64   icon_32x32@2x.png
render 128  icon_128x128.png
render 256  icon_128x128@2x.png
render 256  icon_256x256.png
render 512  icon_256x256@2x.png
render 512  icon_512x512.png
render 1024 icon_512x512@2x.png

iconutil -c icns "$ICONSET" -o "$OUT"
rm -rf "$ICONSET"
echo "==> Wrote $OUT"
