## Why

Stop Recording while the meeting is still live ends the transcript, and the next capture poll opens a new transcript for the same meeting.
`CaptureEngine.finishCurrentSession()` calls `SessionCoordinator.reset()`, so the coordinator forgets the meeting and the next observation of it starts a fresh session.
The user asked Steno to stop, and Steno starts again 1.5 seconds later (2026-12-04 audit, last item).

## What Changes

- Stop Recording ends the transcript, as before.
- Steno then ignores that same meeting until it ends: the meeting is no longer detected past the grace window, or a different meeting starts.
- The next meeting records normally.
- The capture detail view and the menu bar panel already share one Stop path (`finishCurrentSession()`), so both get the fix.
- Turning automatic watching off still forgets the meeting, so turning it back on begins a fresh session (unchanged behavior).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `meeting-capture`: two new requirements, "Stop Recording ignores the stopped meeting" and "The ignore after Stop ends with the meeting".

## Impact

- `Sources/StenoCore/Capture/CaptureSession.swift`: `SessionCoordinator` gains an ignore state for a stopped meeting.
- `Sources/StenoCore/Capture/CaptureEngine.swift`: `finishCurrentSession()` asks the coordinator to ignore the meeting; `stopPolling()` still resets it.
- Tests: `Tests/StenoTests/CaptureEngineTests.swift`.
- No UI change. No settings change.
