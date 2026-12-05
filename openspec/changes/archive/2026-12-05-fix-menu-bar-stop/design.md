## Context

The menu bar gated Stop Recording on `case .recording`; the capture detail view showed it for every `.capturing` phase.
Two separate conditions let the surfaces disagree when `CapturePillState` gained `noCaptions`.

## Decisions

- One predicate, `CapturePillState.offersStop`, written as an exhaustive switch so a new state must choose a side at compile time.
- Both views read it from `model.captureState`.
  In the detail view this only drops Stop for a capturing phase with no session, a state `derive` already shows as watching.
- The test derives states over random phases, sessions, polling, and caption flags, and checks `offersStop` equals "phase is capturing and a session exists".

## Risks

- None beyond the menu bar panel gaining one row in the No captions state; the `menubar-no-captions` snapshot was reviewed light and dark.
