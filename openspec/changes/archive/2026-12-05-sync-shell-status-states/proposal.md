## Why

The app-shell requirement "Consistent shell status presentation" lists four capture states (permission-needed, not-watching, watching, recording).
The shared state `CapturePillState` gained a fifth, `noCaptions`, in the archived change `warn-when-captions-off`, and the shell presents it in the capsule, popover, and menu bar.
The spec no longer names every state the shell shows.

## What Changes

- The "Capture state changes" scenario names the no-captions state alongside the other four.
- No code change: the shell already presents the state, and `menuBarSymbols` and `accessibleStatePresentation` in `Tests/StenoTests/AppShellTests.swift` now cover it.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `app-shell`: Consistent shell status presentation (names the no-captions state).

## Impact

- `openspec/specs/app-shell/spec.md` only.
