## Why

A two-minute Slack huddle on 2026-12-03 (11:57:44 to 11:59:49, Slack's own log) left no transcript.
Steno found it (the Slack diagnostic was written at 11:58:51), but Slack's log has no `huddles-captions-turned-on` event that day, unlike all three earlier huddles, and the dump holds no caption text.
Steno only reads captions, so a meeting with captions off yields nothing; the empty session was discarded, and nothing told the user why.
Separately, the Settings wait after captions stop could not go below 30 seconds: 30 was the floor.

## What Changes

- A meeting live for 15 seconds with no caption line shows a `No captions` status and posts one notification per meeting: `Turn on captions in <platform> so Steno can capture this meeting.`
  The status clears as soon as a caption arrives, and resets for the next meeting.
- The grace window defaults to 15 seconds and ranges from 15 to 180 in 15 second steps; a stored value snaps to the nearest step.
- A settings file written before this change that stores exactly 30 (the old floor) moves to 15 once; the file now carries a version.
- The Capture footer says Steno reads captions and that the status reports a meeting with none.
- Not in this change: turning captions on automatically, and transcribing audio.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Configurable grace window (15 second default, 15 to 180 in 15 second steps, one-time move of the old floor) and Persistent capture status indicator (a no-captions state and notification).

## Impact

- `Sources/StenoCore/Capture/CaptureEngine.swift`: `noCaptionsAfter`, `captionsMissing`, one warning per session.
- `Sources/StenoCore/Capture/CaptureNotifier.swift`: `captionsMissing(title:platform:)`.
- `Sources/StenoCore/Surfaces/CaptureStatusPill.swift`, `AppModel.swift`: the `noCaptions` state.
- `Sources/StenoCore/Capture/CaptureSettings.swift`, `CaptureSession.swift`: range, step, default, versioned file.
- `Sources/StenoCore/Surfaces/SettingsView.swift`: footer text.
- New `Tests/StenoTests/NoCaptionsPropertyTests.swift`; grace tests in `CaptureSettingsTests.swift`.
