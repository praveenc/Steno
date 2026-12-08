#!/usr/bin/env bash
#
# Build the current checkout, replace /Applications/Steno.app, and open it.
#
# Usage:
#   Scripts/install-local.sh
#
# Use it to try a branch before merging. With the "Steno Local Signing" identity
# (Scripts/make-signing-identity.sh, once per Mac) the Accessibility and Screen
# Recording grants carry over from build to build; without it, each install asks
# for them again.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="/Applications/Steno.app"

"$ROOT/Scripts/bundle.sh"

if pgrep -xq Steno; then
    echo "==> Quitting Steno"
    osascript -e 'quit app "Steno"' >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -xq Steno || break; sleep 0.5; done
fi

echo "==> Installing $APP"
rm -rf "$APP"
ditto "$ROOT/dist/Steno.app" "$APP"
open "$APP"
echo "==> Running $(defaults read "$APP/Contents/Info" CFBundleShortVersionString) (build $(defaults read "$APP/Contents/Info" CFBundleVersion))"
