#!/usr/bin/env bash
#
# Put Steno back in a first-run state so the setup wizard shows again, and
# restore the previous state afterwards. Transcripts and notes are never touched.
#
# Usage:
#   Scripts/reset-first-run.sh                 back up and remove the setup flag and settings
#   Scripts/reset-first-run.sh --keys          also delete the stored provider keys
#   Scripts/reset-first-run.sh --permissions   also reset Accessibility and Screen Recording
#   Scripts/reset-first-run.sh --restore       put the newest backup back
#
# Steno keeps its state in ~/.steno, outside the app, so reinstalling the app
# keeps it; that is why the wizard does not come back on its own. Backups go to
# ~/.steno/backups/<timestamp>/. Keys are deleted, not backed up: save them again
# in Settings. Leave permissions alone unless testing the permission steps: with
# the "Steno Local Signing" identity, rebuilds keep the grants.

set -euo pipefail

BUNDLE_ID="dev.steno.Steno"
BASE="$HOME/.steno"
BACKUPS="$BASE/backups"
FILES=(onboarding.json summarization-settings.json capture-settings.json)

keys=false
permissions=false
restore=false
for arg in "$@"; do
    case "$arg" in
        --keys) keys=true ;;
        --permissions) permissions=true ;;
        --restore) restore=true ;;
        -h|--help) sed -n '2,16p' "$0"; exit 0 ;;
        *) echo "error: unknown option $arg (see --help)" >&2; exit 1 ;;
    esac
done

# Stop Steno first, so a running copy cannot write its settings back.
if pgrep -xq Steno; then
    echo "==> Quitting Steno"
    osascript -e 'quit app "Steno"' >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -xq Steno || break; sleep 0.5; done
    pgrep -xq Steno && { echo "error: Steno is still running; quit it and retry" >&2; exit 1; }
fi

if $restore; then
    latest="$(ls -1d "$BACKUPS"/*/ 2>/dev/null | sort | tail -1)"
    [[ -n "$latest" ]] || { echo "error: no backup in $BACKUPS" >&2; exit 1; }
    echo "==> Restoring $latest"
    cp -p "$latest"*.json "$BASE/"
    echo "==> Done. Open Steno to continue where you left off."
    exit 0
fi

stamp="$(date +%Y%m%d-%H%M%S)"
dest="$BACKUPS/$stamp"
mkdir -p "$dest"
for f in "${FILES[@]}"; do
    if [[ -f "$BASE/$f" ]]; then
        cp -p "$BASE/$f" "$dest/"
        rm "$BASE/$f"
        echo "    removed $f (backed up)"
    fi
done
echo "==> Backup: $dest"

if $keys; then
    for account in provider-key openrouter-key; do
        security delete-generic-password -s "$BUNDLE_ID" -a "$account" >/dev/null 2>&1 \
            && echo "    deleted Keychain item $account" || true
    done
fi

if $permissions; then
    tccutil reset Accessibility "$BUNDLE_ID" >/dev/null && echo "    reset Accessibility"
    tccutil reset ScreenCapture "$BUNDLE_ID" >/dev/null && echo "    reset Screen Recording"
fi

echo "==> Done. Open Steno to see the setup wizard; run with --restore to undo."
