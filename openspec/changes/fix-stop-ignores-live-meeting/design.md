## Context

`SessionCoordinator` turns observations into `started`, `continued`, `switched`, `ended`, and `idle`.
A manual Stop (`CaptureEngine.finishCurrentSession()`) finalizes the transcript and calls `coordinator.reset()`, which clears `current`.
On the next poll the same meeting is still visible, so `advance` returns `started` and the engine opens a new transcript.

The capture detail view (`CaptureStatusPill`) and the menu bar panel (`MenuBarView`) both call `engine.finishCurrentSession()`.
The quit path (`AppModel.finalizeForTermination()`) calls it too, and the process exits after it.
`stopPolling()` calls it when the user turns automatic watching off.

## Goals / Non-Goals

Goals:

- After Stop, the same meeting does not start a new transcript on later polls.
- The ignore ends when the meeting ends or a different meeting starts.
- One fix in shared code, so every Stop surface behaves the same.

Non-goals:

- A UI state for "stopped, ignoring this meeting". The status shows idle, as after any end.
- A way to resume recording the stopped meeting.

## Decisions

### 1. The coordinator keeps tracking the stopped meeting, and hides it

`SessionCoordinator.ignoreCurrent()` keeps `current`, `lastActive`, and the connected-time reference, and sets a flag.
While the flag is set, `advance` runs the normal rules and then maps the outcome:

- `continued` becomes `idle`: the same meeting is ignored.
- `switched(ended:started:)` becomes `started`, and the flag clears: a different meeting records.
- `ended` becomes `idle`, and the flag clears: the meeting is gone.

The coordinator already defines "the same meeting", "a different meeting", and "the meeting ended" (grace window, process-running grace, and the four switch signals).
Reusing it keeps one definition of a meeting boundary.
The engine needs only one changed line in `finishCurrentSession()`.

Alternatives considered:

- Store the stopped meeting's identity (platform, id, title) in the engine and skip matching observations.
  Rejected: it duplicates the switch rules, and Zoom often has an empty id and a generic title, so a match on identity alone is weak.
- Clear the ignore on the first poll with no observation.
  Rejected: a single Accessibility dropout or a screen share returns no observation, and the next poll would open a new transcript, which is the bug.
  The grace window exists to bridge such gaps.
- Change only the views (hide Stop, or disable capture for a time).
  Rejected: the root cause is the coordinator reset, and a time-based pause is wrong for both short and long meetings.

### 2. Turning watching off still forgets the meeting

`stopPolling()` calls `finishCurrentSession()` and then `coordinator.reset()`.
The "Automatic watching and resume" requirement says turning watching back on begins a fresh session.
Turning watching off is a teardown, not a Stop of one meeting.

### 3. `.ended` while ignoring maps to `idle`

The engine treats `ended` as "finalize the open transcript".
Nothing is open while ignoring, so `idle` states the truth and keeps the engine's switch unchanged.

## Risks / Trade-offs

- [A new meeting that the switch signals cannot tell apart from the stopped one] → it is ignored until it ends.
  This is the same limit the coordinator has today for two same-titled meetings on a title-only platform, and it is in the spec.
- [Stop during the grace hold after the meeting already went away, then a rejoin of the same meeting within the grace window] → the rejoin is ignored until it ends.
  This matches the owner decision: the user stopped that meeting.
- [The status reads idle while the meeting is live] → expected after Stop; no new state was asked for.
