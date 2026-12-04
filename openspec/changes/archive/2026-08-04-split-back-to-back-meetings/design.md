## Context

`SessionCoordinator` is a pure state machine: `advance(_ observation: MeetingObservation?,
sourceProcessRunning:now:)` turns a stream of observations into `.started`, `.continued`,
`.ended`, `.switched`, or `.idle`. The engine already turns `.switched(ended:started:)` into
finalize-then-begin, so producing a `.switched` outcome yields two clean transcripts with no
other engine change.

Today the only switch trigger is a different non-empty meeting id:

```swift
let isSwitch = !session.meetingId.isEmpty
    && !obs.meetingId.isEmpty
    && session.meetingId != obs.meetingId
```

`ZoomMeetingSource` already reads the connected-time element (as a boolean) for the
screen-share lifeline, via `hasConnectedTime`, matching `["connected time", "Time remaining"]`
against a node's description or value. `MeetingObservation` carries platform, meetingId,
rawTitle, and captions. `SlackCaptureDiagnostics` already dumps the Slack AX tree to
`~/.steno/logs/` when a huddle yields no captions, throttled by the log file's mtime.

Polling is every ~1.5s. The macOS target is 26.

## Goals

- Split two back-to-back meetings into separate transcripts even when the meeting id is empty.
- Keep the boundary decision in the pure, unit-tested state machine, not in the AX reader.
- Do not regress the screen-share hold (which needs the long grace window and the
  connected-time presence signal).
- Capture the real Zoom AX tree for the screen-share caption-miss case, without attempting to
  fix that miss in this change.

## Decisions

### Decision: Normalize connected time to elapsed-since-join seconds

Parse the connected-time element to an integer "elapsed seconds since join":

- Paid: `"My connected time is HH:MM:SS"` -> H*3600 + M*60 + S. Increases monotonically within
  a meeting.
- Free: `"Time remaining, MM:SS"` (counts down from the plan cap) -> `elapsed = cap - remaining`
  using a 40-minute cap, clamped at zero. Also increases monotonically within a meeting.

Both representations rise within one meeting and drop toward zero on a new join, so a single
rule ("a drop in elapsed beyond a tolerance means a new meeting") works across plans. When the
timer is absent (the user disabled "Show my connected time"), the value is nil and this signal
is simply unavailable, falling back to the title-change signal.

Rationale: one uniform, monotonic quantity makes the reset detection a trivial comparison and
keeps the coordinator logic plan-agnostic.

### Decision: Detect a reset as a decrease beyond a tolerance, not a return-to-zero

Within a meeting the elapsed value only ever increases (about +1s per real second, so +1..3s
between polls). A new meeting resets it from minutes down to near zero. Rather than test for
"near zero" (which a mid-meeting first observation would fail), the coordinator remembers the
last-seen elapsed for the current session and treats a decrease greater than a small tolerance
(`connectedResetTolerance`, a handful of seconds, comfortably above poll jitter) as a reset,
hence a switch. A missing value on either side disables the check for that step; the last-seen
value is only updated when a value is present.

Rationale: a decrease is the unambiguous, monotonic-break signal; a tolerance absorbs parse
jitter without risking a false split from normal advancement.

### Decision: Title change is a second, independent switch signal

A switch is also declared when the current session has a non-empty title and the new
observation has a non-empty title that differs (after the existing `TitleHygiene.clean`). Empty
or generic titles never trigger a switch, so a meeting whose title momentarily drops to empty
is a continuation, not a split.

Rationale: covers two different scheduled meetings back-to-back (the common case) and carries
the load when the connected-time timer is disabled. Kept conservative (both sides non-empty) so
a transient title read does not fragment one meeting.

### Decision: Parse in the source, decide in the coordinator

`ZoomMeetingSource` parses the connected-time seconds and puts them on `MeetingObservation` as
an optional `connectedElapsed: Int?`. The coordinator holds the last-seen value and makes the
switch decision. This preserves the existing split of responsibilities: the AX reader is a pure
tree walk, and the boundary logic stays in the pure state machine that the tests drive without
a live meeting.

### Decision: Zoom AX diagnostic mirrors the Slack one, scoped to this change as data-only

Add `ZoomCaptureDiagnostics` that dumps the Zoom AX tree to
`~/.steno/logs/zoom-capture-diagnostic.txt` when a meeting is active (a window, caption root, or
connected time was seen) but `readCaptions` returned nothing, throttled by the log file's mtime
exactly like the Slack diagnostic. It never affects capture. This change ships the capture, not
a fix for reading captions during a screen share; that fix waits for a real dump so it is exact
rather than a blind depth or bundle-id change.

## Risks / Trade-offs

- Connected-time reset only fires when the timer is enabled. Mitigation: the title-change
  signal covers titled meetings; the two together cover most back-to-back cases. A back-to-back
  of two untitled meetings with the timer disabled would still merge; documented as a known
  gap.
- A false reset would split one meeting into two. Mitigation: the value is monotonic within a
  meeting, and only a decrease beyond a tolerance counts, so normal advancement never triggers
  it; unit tests pin the tolerance behavior.
- The diagnostic walks the Zoom tree when captions are missing. Mitigation: mtime throttled and
  node/depth capped like the Slack diagnostic, so a long caption-less meeting cannot dump on
  every poll.

## Migration / Rollout

Pure capture-logic change plus a local diagnostic; no data or settings migration. Rebuild and
reinstall the bundle for the running app to pick it up.

## Notes moved from STATUS.md (2026-12-04)

Known gap: `readTitle` returns "Untitled meeting" more often than it should; hardening it would let the title-change signal carry more load.
