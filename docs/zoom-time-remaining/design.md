## Context

Zoom exposes one timer element whose text is either "My connected time is HH:MM:SS" (elapsed since join, when "Show my connected time" is on) or "Time remaining, MM:SS" or "H:MM:SS" (a countdown).
`parseConnectedElapsed` turns both into `connectedElapsed`, an elapsed-since-join value, and `SessionCoordinator` splits on a drop of at least 60 seconds from a prior value of at least 120 seconds.
For a countdown it assumes the free plan's 40 minute cap: `elapsed = max(0, 2400 - remaining)`.
On this paid account the countdown runs to the meeting's scheduled end, so a remaining time above 40:00 yields 0 and the reset rule sees no movement.

## Goals / Non-Goals

**Goals:**

- A countdown timer never splits one meeting, including when the host extends it.
- Two back-to-back meetings with countdown timers and empty identifiers split when their end instants differ in a way an extension cannot explain.

**Non-Goals:**

- Changing the elapsed-timer rule or its thresholds.
- Reading the scheduled start or end from anywhere other than the timer.

## Decisions

- **Model the countdown as an end instant.**
  `end = observedAt + remaining` is constant within a meeting (within poll jitter) and changes only on an extension or a new meeting.
  Alternative: keep deriving elapsed from an assumed cap; it lost because the cap is not 40 minutes on paid accounts and is unknown in general.
- **An end instant that moves earlier by more than a tolerance is a new join; one that moves later is an extension and continues.**
  A new back-to-back meeting usually ends later than the one before it, so this alone would miss the common case.
  That is the open question below, and the reason this design is blocked.
- **Stop emitting `connectedElapsed` from a countdown.**
  Feeding a countdown-derived value into the elapsed rule is what makes an extension look like a reset.

## Data needed (blocking)

The rule for "the end moved later" cannot be chosen without seeing what Zoom shows in these cases on the owner's account:

1. A meeting the host extends: the timer text just before and just after the extension.
2. Two back-to-back meetings joined within the grace window: the last timer text of the first and the first timer text of the second.
3. Whether the countdown element exists at all for an unscheduled (instant) meeting.

Each reading needs the timer text and the wall-clock time it was read.
`ZoomCaptureDiagnostics` writes the AX tree to `~/.steno/logs/zoom-capture-diagnostic.txt` only when captions are missing, so it may not catch these; a one-off read of the timer element during a live meeting is enough.

## Risks / Trade-offs

- [Without a rule for a later end, countdown-only back-to-back meetings with empty ids still merge] → The same as today on this account; the title and meeting-id signals still split meetings that differ in either.
- [An extension that also changes the title] → Already split by the title rule; no change.
