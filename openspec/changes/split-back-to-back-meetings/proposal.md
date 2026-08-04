## Why

Two back-to-back Zoom meetings with only a short gap between them (the user jumped from a
noon-to-1pm call straight into a 1pm-to-2pm call in under ten seconds) were captured into a
single two-hour transcript instead of two. A merged transcript then summarizes as one
incoherent meeting, and the notes are wrong.

Root cause, from the code:

1. The meeting id is empty in practice. `ZoomMeetingSource.readMeetingId` can only read the
   numeric id when the "Meeting Info" panel is open, which it normally is not, so every
   observation carries an empty id (the file is named `Zoom_unknown_...`). The session state
   machine's only "new meeting" trigger, `isSwitch`, requires both the old and new ids to be
   non-empty and different, so with empty ids it never fires and an empty id is explicitly
   treated as a continuation.
2. The grace window is longer than the gap. The coordinator deliberately bridges gaps up to
   the grace window (60s, or 90s while the Zoom process is still running) so a screen share or
   a brief Accessibility dropout does not fragment one meeting. A sub-ten-second gap is well
   inside that window, so meeting one never finalizes and meeting two's captions append to it.

There is no per-meeting identifier anywhere in the Zoom Accessibility tree (the numeric id is
panel-gated and reused across recurrences; the true per-instance UUID exists only at Zoom's
API layer, which a passive reader cannot reach). So the boundary must be inferred from signals
that do change on a new join.

## What Changes

- Add two boundary signals to the pure session state machine so a new meeting is detected even
  when the meeting id is empty:
  - Connected-time reset. Zoom's "My connected time is HH:MM:SS" is elapsed-since-join: it
    increases monotonically within one meeting and resets toward zero on a new join (the free
    plan's "Time remaining" is the mirror image, counting down from ~40:00 and resetting up).
    A significant drop in normalized elapsed time means a new meeting, so the coordinator ends
    the current session and starts a new one. This is the signal that catches the reported
    case, where both meetings were untitled with empty ids.
  - Title change. A non-empty meeting title changing to a different non-empty title is a
    switch. This covers the common case of two different scheduled meetings back-to-back, and
    complements the connected-time signal for titled meetings.
- Thread the parsed connected-time seconds through the observation so the state machine can
  compare it across polls. Parsing lives in the Zoom source; the decision lives in the pure,
  unit-tested coordinator.
- Add a best-effort, local-only Zoom Accessibility diagnostic that dumps the Zoom AX tree to
  `~/.steno/logs/` when a meeting is active but no captions are found (the screen-share
  caption-miss case), so a later fix for reading captions during a screen share can be based
  on the real tree rather than guesswork. This change does not itself fix screen-share caption
  reading; it only captures the data.

## Impact

- Affected specs: `meeting-capture` (a new requirement that back-to-back meetings split into
  separate transcripts, and a modification acknowledging the connected-time reset and title
  change as session-boundary signals alongside the meeting id).
- Affected code: `ZoomMeetingSource` (parse connected-time seconds; add the diagnostic hook),
  `MeetingObservation` (carry the optional connected-time value), `SessionCoordinator` (detect
  a reset or title change as a switch), a new `ZoomCaptureDiagnostics` mirroring the existing
  `SlackCaptureDiagnostics`. No change to persisted data or the summarizer. The connected-time
  reset only fires when the user has "Show my connected time" enabled; the title-change signal
  is the fallback for titled meetings when it is not.
