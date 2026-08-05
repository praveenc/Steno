## Context

`SessionCoordinator.advance` detects a new meeting by id change, title change, or a
connected-time reset. `ZoomMeetingSource.isMeetingActive(hasWindow:hasCaptionRoot:
hasConnectedTime:)` is the OR of three signals; `hasMeetingWindow` matched only the
"Zoom Meeting" window title or a caption table. When the meeting video pops out to the
"zoom floating video window" (minimize or screen share), all three signals were false, so
`currentObservation` returned nil and the session timed out on the 90s process-running grace.

The connected-time reset rule was `last - now > connectedResetTolerance` (a few seconds), which
fires on any meaningful decrease, including a mid-meeting reconnect that drops the counter but
not to zero.

## Goals

- Keep one session alive across a floating-video (share/minimize) stretch.
- Make the connected-time reset fire only for a genuine new join, never a reconnect dip or early
  jitter.
- Preserve the back-to-back split the previous change delivered.

## Decisions

### Decision: The floating video window is a meeting-active signal

Add "zoom floating video window" to the set of meeting window titles `hasMeetingWindow` matches.
The floating window is present throughout a pop-out/share, so recognizing it keeps
`isMeetingActive` true and the session continuous. "Zoom Workplace" (the home/idle window) is
excluded, so an open-but-idle Zoom does not hold a session open.

Rationale: directly addresses the observed split, and finally closes the screen-share split for
setups where the connected-time element disappears once the video floats (the earlier
connected-time lifeline does not cover that state).

### Decision: Reset means near zero from a substantial prior value

Replace the decrease-tolerance rule with: a reset counts only when the new elapsed value is at
most a small floor (`connectedResetFloor`, default 30s) AND the previous value was at least a
substantial minimum (`connectedResetMinPrior`, default 120s). The elapsed-since-join value
increases monotonically within a meeting and resets to ~0 on a new join, so a real back-to-back
join clears both conditions. A mid-meeting reconnect that dips the counter to, say, 15 minutes
fails the floor; an early-meeting dip fails the substantial-prior check.

Rationale: a false split corrupts a real meeting's transcript, which is worse than a false
merge. Requiring a near-zero landing from a substantial start makes the signal specific to a
genuine new join.

## Risks / Trade-offs

- A back-to-back join where the second meeting is observed only after its connected time has
  already climbed above the floor would miss the reset. Mitigation: polling is ~1.5s, so the
  first observation of a new join lands within a couple of seconds of zero, well under the
  floor; the title-change signal also still applies for titled meetings.
- Recognizing the floating window could, in theory, hold a session open if Zoom leaves a
  floating window up after a meeting ends. Mitigation: when the meeting truly ends the floating
  window is torn down with the rest, so the normal grace path still finalizes; this is the same
  lifecycle the "Zoom Meeting" window already relied on.

## Migration / Rollout

Pure capture-logic refinement; no data or settings migration. Rebuild and reinstall the bundle.
