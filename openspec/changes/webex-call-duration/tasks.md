## 1. Read the timer

- [x] 1.1 Add `WebexMeetingSource.readCallDuration(_ window:)`: find an `AXStaticText` at depth <= 4 whose title or description is `Call duration` (case-insensitive) and return `ZoomMeetingSource.parseConnectedElapsed(valueText)`, or nil.
- [x] 1.2 Pass the result as `connectedElapsed` in `currentObservation()`.

## 2. Extend the in-meeting signal

- [x] 2.1 In `windowHasMeetingToolbar`, accept an `AXStaticText` whose title or description is `Call duration` or `Meeting duration`.

## 3. Tests

- [x] 3.1 Fixture: a window shaped like the real dump (title, `Meeting Info` button, `Call duration` static text with `value: "09:24"`, leave button) yields `connectedElapsed == 564`.
- [x] 3.2 Fixture: `H:MM:SS` value parses to the right seconds; a window with no timer yields nil; a `Call duration` text at a depth beyond the cap is ignored.
- [x] 3.3 Fixture: a window whose only in-meeting signal is the `Call duration` text is detected by `findMeetingWindow`; the existing `Meeting duration` case still detects.
- [x] 3.4 Coordinator: two WebEx observations with empty ids and the same title, where the second's `connectedElapsed` drops from 900 to 30, produce `.switched`. (Confirms the reader output actually drives the split.)

## 4. Verify and land

- [x] 4.1 `swift build` warning-free; full suite green.
- [x] 4.2 `openspec validate webex-call-duration --strict`.
- [ ] 4.3 Update `STATUS.md`, commit inside the container, archive the change.
