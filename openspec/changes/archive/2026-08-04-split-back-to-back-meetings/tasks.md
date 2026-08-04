# Tasks

## 1. Reproduce the bug (red first)

- [x] 1.1 Add a `SessionCoordinator` test: two meetings with empty ids, the connected-time elapsed resetting from a large value toward zero across a sub-grace-window gap, expecting `.switched` (fails against current code).
- [x] 1.2 Add an engine-level test driving the same scenario through `CaptureEngine.tick`, asserting two separate transcript files result (fails against current code).

## 2. Thread the connected-time value

- [x] 2.1 Add a connected-time parser to `ZoomMeetingSource` that normalizes "My connected time is HH:MM:SS" and "Time remaining, MM:SS" to elapsed-since-join seconds (nil when absent).
- [x] 2.2 Add an optional `connectedElapsed: Int?` to `MeetingObservation`, populated by `ZoomMeetingSource.currentObservation`, defaulted nil for other sources and the convenience initializer.
- [x] 2.3 Add unit tests for the parser: paid format, free format, missing, and malformed.

## 3. Detect the boundary in the coordinator

- [x] 3.1 In `SessionCoordinator`, remember the last-seen connected-elapsed for the current session and treat a decrease beyond a tolerance (`connectedResetTolerance`) as a switch.
- [x] 3.2 Also treat a non-empty title changing to a different non-empty (cleaned) title as a switch.
- [x] 3.3 Ensure a missing connected value, or normal increase, never triggers a switch (continuation), with unit tests including the tolerance boundary.

## 4. Zoom AX diagnostic (data-only, for the screen-share caption miss)

- [x] 4.1 Add `ZoomCaptureDiagnostics` mirroring `SlackCaptureDiagnostics`: dump the Zoom AX tree to `~/.steno/logs/zoom-capture-diagnostic.txt`, mtime-throttled and depth/node capped.
- [x] 4.2 Call it from `ZoomMeetingSource` (or the engine) only when a meeting is active but `readCaptions` returned nothing; never affect capture.

## 5. Verify

- [x] 5.1 `swift build` and `swift test` green on the host; the red tests from step 1 now pass.
- [x] 5.2 Rebuild and reinstall the bundle for the next real meeting.

## 6. Ship

- [x] 6.1 Sensitive-file check, then commit on the fix branch inside the git-ops container.
- [x] 6.2 Archive the change and update STATUS.md.
