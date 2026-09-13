## Why

The first real WebEx Accessibility tree captured by `WebexCaptureDiagnostics` (from a live meeting on 2026-09-11) shows the meeting window exposes an elapsed-since-join timer: an `AXStaticText` titled `Call duration` whose value is a `MM:SS` clock, a direct child of the meeting window.
`WebexMeetingSource` does not read it and always passes `connectedElapsed: nil`.

That gap has a concrete cost. The session coordinator splits back-to-back meetings on three signals: a non-empty meeting id changing, a non-empty title changing, or the elapsed-since-join timer resetting.
WebEx supplies no id, so today a title change is its only split signal, and two consecutive WebEx meetings that share a title (a recurring series, a generic subject, a reused personal room) merge into one transcript and one note.
Zoom reads its equivalent timer for exactly this reason. WebEx can now do the same, against a node we have seen rather than guessed at.

The same dump also shows the reader's meeting-window detection looks for a static text described `Meeting duration`, but this WebEx build labels the timer `Call duration` in its title. That detection signal is dead on current WebEx; the leave and closed-caption button signals are what actually detect the window today.

## What Changes

- `WebexMeetingSource` reads the `Call duration` timer from the meeting window and reports it as `connectedElapsed`, reusing Zoom's clock parser so `MM:SS` and `H:MM:SS` both resolve to seconds.
- `windowHasMeetingToolbar` also accepts the `Call duration` static text (by title or description) as an in-meeting signal, alongside the existing `Meeting duration` check, so the timer-based detection works on the current build.
- Fixture tests cover reading the timer, its absence, and the toolbar signal, with the node shapes taken from the real dump.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `meeting-capture`: the `Capture session lifecycle` requirement already scopes the connected-time reset to "a platform that exposes an elapsed-since-join timer" and states that a title-only platform relies on the title alone. No wording change is needed; WebEx simply moves from the second group to the first. A scenario is added under `Deterministic caption extraction contract` so the WebEx timer read is a spec'd, fixture-tested reader behavior like Zoom's.

## Impact

Affected code:

- `Sources/StenoCore/Capture/Sources/WebexMeetingSource.swift`: read the timer, pass `connectedElapsed`, extend the toolbar signal.
- `Sources/StenoCore/Capture/Sources/ZoomMeetingSource.swift`: `parseConnectedElapsed` becomes reachable from the WebEx reader (it is already `static` and internal; no behavior change).
- `Tests/StenoTests/AXReaderTests.swift`: WebEx fixtures for the timer and the toolbar signal.

No change to data formats, file locations, settings, the coordinator's split thresholds, or the other platforms' readers.

Out of scope, unchanged:

- WebEx still has no stable meeting id and no `isCaptureProcessRunning` override. The timer gives it the reset-based split; screen-share continuity on the long process grace remains Zoom-only.
- Which caption layout current WebEx renders is still unknown: the dump was taken before captions were switched on. Capture is confirmed working (a 322-line transcript from the same meeting), just not which of the three readers produced it.
