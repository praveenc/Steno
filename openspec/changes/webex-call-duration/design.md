## Context

`WebexMeetingSource` passes `connectedElapsed: nil` because, until now, nobody had seen a WebEx timer node. The 2026-09-11 diagnostic dump shows one, as a direct child of the meeting window:

```
role=AXWindow title="AWS: FS - Bedrock sync "
    role=AXButton title="Meeting Info"
    role= desc="Webex"
    role=AXStaticText value="AWS: FS - Bedrock sync "
    role=AXStaticText title="Call duration" value="09:24"
    ...
    role=AXButton title="Closed captions more options"
    role=AXButton title="Leave meeting"
```

The label is in the node's `title`, the clock is in its `value`, and it sits at depth 1 under the window. The reader's existing toolbar check looks for `desc == "Meeting duration"`, which this build does not produce.

The coordinator already handles a timer: `connectedReset` fires when the value drops by more than `connectedResetDrop` (60s) from a prior value of at least `connectedResetMinPrior` (120s). Zoom feeds it through `parseConnectedElapsed`, which extracts the first 2- or 3-part clock from a string. Nothing downstream is WebEx-specific.

## Goals / Non-Goals

**Goals:**

- WebEx observations carry `connectedElapsed` when the `Call duration` text is present, so back-to-back WebEx meetings split on the timer reset like Zoom's do.
- The `Call duration` text also counts as an in-meeting signal, so the timer-based detection path is live on the current build.
- Fixtures mirror the real node shape from the dump.

**Non-Goals:**

- A stable WebEx meeting id, or an `isCaptureProcessRunning` override. Both need different evidence.
- Changing the coordinator's thresholds. They were tuned for Zoom's join latency and there is no WebEx data yet to say they are wrong.
- Handling the timer being hidden (minimized, screen share). When the node is absent the reader returns `nil`, and the coordinator already treats `nil` as "no information" rather than a reset.

## Decisions

### Match the timer by label, then parse the value

Search the meeting window for an `AXStaticText` whose `title` or `desc` equals `Call duration` (case-insensitive), and parse its `valueText`. Matching on the label rather than on "any `MM:SS`-shaped static text" avoids picking up a caption timestamp or a clock in a chat message. Depth is capped at 4: the node is at depth 1 in the real tree, and a small cap keeps the per-poll cost negligible.

Alternative rejected: scanning every static text for a clock shape. Cheaper to write, but the meeting window's caption panel is full of `HH:MM` timestamps and any of them could win.

### Reuse `ZoomMeetingSource.parseConnectedElapsed`

It is already `static`, already tested, and handles both `MM:SS` and `H:MM:SS`. Its countdown branch keys on the word "remaining", which never appears in the WebEx value, so the WebEx path only ever hits the elapsed case. Reaching across to the Zoom type is a little ugly, but moving the parser to a neutral home is a refactor that touches Zoom's call sites and tests for no behavior gain. If a third platform needs it, that is the moment to move it.

### Extend `windowHasMeetingToolbar` rather than replace the `Meeting duration` check

Add a second accepted label. The existing `desc == "Meeting duration"` string may still match an older WebEx build; keeping it costs one comparison. Both labels are checked against title and description so a future build that swaps which attribute carries the label still matches.

## Risks / Trade-offs

**A timer read from the wrong window** -> `findMeeting` already selects the meeting window (the one with toolbar buttons), and the read is scoped to that window, so the always-open hub window titled "Webex" is never searched for the timer.

**A momentary parse failure mid-meeting** -> returns `nil`, which the coordinator ignores (it keeps the last good value). A `nil` can never trigger a reset. Same behavior Zoom relies on.

**The label changes in a future WebEx build** -> the reader degrades to today's behavior (no timer, title-only split). The diagnostic dump, which fires on the empty-captions path, will show the new label. Nothing regresses.

## Migration Plan

None. Rollback is a revert. Verified with `swift build` and the suite on the host; the live behavior (an actual back-to-back split) needs two consecutive same-titled WebEx meetings and is left as a field observation.

## Open Questions

- Does the WebEx value roll to `H:MM:SS` past an hour, or stay `MM:SS` with minutes above 59? Both parse to the right number of seconds with the shared parser, so the answer does not change the code, only the fixture set.
