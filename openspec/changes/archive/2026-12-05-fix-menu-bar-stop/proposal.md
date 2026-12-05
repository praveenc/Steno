## Why

The menu bar panel offered Stop Recording only in the recording state.
In the No captions state (a live session with no caption line yet) the capture detail view offered Stop Recording but the menu bar did not.

## What Changes

- `CapturePillState.offersStop` is true for the recording and No captions states.
- The menu bar panel and the capture detail view both show Stop Recording from it.
- What Stop Recording does is unchanged.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `app-shell`: Menu bar status item (Stop Recording while a session is live, with a no-captions scenario).

## Impact

- `Sources/StenoCore/Surfaces/CaptureStatusPill.swift`, `Sources/StenoCore/Surfaces/MenuBarView.swift`.
- New property test in `Tests/StenoTests/AppShellTests.swift`.
