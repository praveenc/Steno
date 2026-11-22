## Why

`ZoomMeetingSource.parseConnectedElapsed` reads Zoom's "Time remaining, MM:SS" as a free-plan countdown from a fixed 40 minute cap and returns `max(0, 40:00 - remaining)` as elapsed seconds.
On the owner's paid account Zoom shows "Time remaining, H:MM:SS" counting down to the meeting's own scheduled end, not to a 40 minute cap.
Three reads of the 2026-10-27 morning call (17:02Z, 17:48Z, 20:27Z) all add up to the same end, 2026-10-29 19:30Z; the afternoon call read `50:49` (recorded in `STATUS.md`).
Every value above 40:00 parses to 0, so on this account the connected-time reset never fires, and the elapsed-since-join split signal is inert.
When a host extends a meeting, the remaining time jumps up, and under today's parse the derived elapsed value can drop by a large amount and split one meeting into two.

## What Changes

- Treat "Time remaining" as a countdown to an end instant, not as elapsed time, and stop deriving elapsed seconds from a fixed 40 minute cap.
- Infer a new join from the countdown's end instant (observation time plus remaining time) moving, with a rule that tells a new meeting from a host extension.
- Keep the paid "My connected time is HH:MM:SS" path and its large-drop rule unchanged.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `meeting-capture`: "Capture session lifecycle" gains a countdown-timer reset rule beside the elapsed-timer rule.

## Impact

- `Sources/StenoCore/Capture/Sources/ZoomMeetingSource.swift`: the timer parse returns the countdown separately from elapsed time.
- `Sources/StenoCore/Capture/MeetingSource.swift` and `CaptureSession.swift`: the observation carries the countdown, and the coordinator applies the new rule.
- Tests in `AXReaderTests` and `CaptureTests` for the parse and the rule.
