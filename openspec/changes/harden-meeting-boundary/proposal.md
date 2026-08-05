## Why

The back-to-back split fix (split-back-to-back-meetings) over-corrected: it split single
meetings mid-session. Two ~30-minute meetings each became two transcripts, at an ~108s gap in
the caption timestamps, both untitled with empty ids.

The Zoom AX diagnostic added by the previous change captured the cause: during the split the
Zoom app was in a "zoom floating video window" state (the popped-out video shown when the
meeting is minimized or someone screen shares), with no "Zoom Meeting" window, no caption
table, and no connected-time element anywhere. In that state all three meeting-active signals
were false, so Steno saw "no meeting" for the whole floating stretch, the stretch exceeded the
90s process-running grace, the session finalized, and a new one started when the full window
returned. This is the same root cause as the earlier screen-share split; the previous
connected-time lifeline only helps when the connected-time element survives the share, and on
this setup it does not once the video floats.

Separately, the connected-time reset rule introduced by the previous change was too loose: any
decrease beyond a few seconds counted as a new join. A mid-meeting Zoom reconnect also drops
the connected-time counter, so that rule could falsely split a single meeting on a reconnect.
This did not cause today's splits (the floating window did), but it is a real false-split
hazard to close.

## What Changes

- Recognize the "zoom floating video window" as a meeting-active signal, so a session stays
  alive across a screen share or minimize instead of timing out and splitting. The
  "Zoom Workplace" home window is deliberately not a meeting signal, so an open-but-idle Zoom
  does not hold a session.
- Tighten the connected-time reset rule: a new join is inferred only when the elapsed-since-join
  value resets to near zero (a small floor) from a substantial prior value, rather than on any
  decrease. This distinguishes a genuine back-to-back join from a mid-meeting reconnect dip and
  from early-meeting jitter, so a single meeting is never split.

## Impact

- Affected specs: `meeting-capture` (modify the session-lifecycle requirement to make the
  connected-time reset conservative; the meeting-active detection now includes the floating
  video window). No new requirement; this refines the behavior the previous change added.
- Affected code: `ZoomMeetingSource.hasMeetingWindow` (recognize the floating window),
  `SessionCoordinator` (near-zero-from-substantial reset rule replacing the decrease tolerance).
  No change to persisted data or the summarizer.
