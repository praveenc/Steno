#!/usr/bin/env bash
#
# Build and test Steno with the toolchain it actually needs.
#
# Steno uses SwiftUI and Swift Testing. Both depend on pieces that ship only
# inside Xcode, not in the standalone Command Line Tools:
#
#   - SwiftUI's macros (@State, @Bindable, ...) are a compiler plugin,
#     libSwiftUIMacros.dylib, found only in Xcode's platform tree. Under the
#     bare Command Line Tools, `swift build` fails on the first view with
#     "plugin for module SwiftUIMacros not found".
#   - The Swift Testing runner is likewise Xcode-only, which is why `swift test`
#     has always needed DEVELOPER_DIR pointed at Xcode.
#
# This script pins DEVELOPER_DIR for one invocation and forwards to `swift`, so
# `Scripts/swift.sh build` and `Scripts/swift.sh test` work from any shell
# without changing the machine-wide xcode-select or requiring a shell hook.
#
# A caller-provided DEVELOPER_DIR is respected, for a non-default Xcode install.

set -euo pipefail

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
if [[ ! -d "$DEVELOPER_DIR/Platforms/MacOSX.platform" ]]; then
    echo "error: DEVELOPER_DIR=$DEVELOPER_DIR is not an Xcode toolchain." >&2
    echo "       Steno needs Xcode (not just the Command Line Tools) to build." >&2
    echo "       Install Xcode, or point DEVELOPER_DIR at its Contents/Developer." >&2
    exit 1
fi

exec swift "$@"
