## Context

Capture already runs above the surfaces via `AppModel` (owned by `RootView`), so
watching does not stop on tab switches. Two gaps remain:

1. A late Accessibility grant does not resume watching. Re-signing the ad-hoc
   bundle on each install drops the Accessibility grant, so at launch the app is
   often untrusted, `startPolling()` bails, and nothing retries once the user
   grants access.
2. The Record surface is a full navigable tab whose only job is status the user
   wants from anywhere. It also carried the only manual Start and Stop controls,
   which are now redundant.

## Goals

- Watching is always on: it starts on launch when permitted and resumes by
  itself when permission is granted later. No manual start or stop.
- Capture status is visible from every surface.
- Nothing useful from the Record surface is lost.

## Decisions

### Remove the Record surface; default to Notes
`Surface` drops `record`, leaving `notes` and `settings`. `RootView` selects
Notes on launch. The Record surface's job (status plus a few actions) moves into
the indicator and its popover.

### Status indicator in the sidebar footer
The indicator is pinned to the bottom of the sidebar with
`safeAreaInset(edge: .bottom)`, so it stays visible on every surface without
covering content. A menu bar item was considered and rejected: it is less
discoverable and duplicates window chrome for a single-window app.

The indicator face is a colored dot plus a short label:
- Recording: red pulsing dot, the meeting title, and a live elapsed timer.
- Watching: green pulsing dot, "Watching".
- Not watching: gray dot, "Not watching" (only when the launch toggle is off).
- Grant Accessibility: amber dot, "Grant Accessibility".

Clicking the indicator opens a popover with the live detail (elapsed, line
count, last saved transcript, Summarize, Reveal, Show in Finder) and, in the
needs-permission state, the Grant Access, Open System Settings, and Recheck
controls carried over from the Record surface.

The dot color, pulse, and label are derived by a pure `CapturePillState.derive`
function so the mapping is unit tested without a view.

### Self-healing permission resume
`AppModel.refreshAndResume()` re-checks permission and starts watching when it
should be running but is not (permitted, launch toggle on, not already polling).
It is called:
- once on launch from `start()`, and
- whenever the app becomes active (`NSApplication.didBecomeActiveNotification`),
  which fires when the user returns from System Settings after granting access.

Driving resume off app activation is event based, so there is no idle polling
loop churning while permission is missing. The existing per-poll trust guard in
`tick()` remains as a backstop.

Toggling "Start watching on launch" now applies live through a new
`CaptureSettingsModel.onStartWatchingChange` hook: turning it on resumes
watching, turning it off stops it. This keeps Settings as the single control now
that the Record buttons are gone.

## Alternatives considered

- Run the poll loop continuously and let `tick()` no-op while untrusted. Simpler
  wiring, but it spins a timer for no reason while permission is missing and
  muddies the meaning of `isPolling`. Rejected in favor of event driven resume.
- Keep a slim Record surface. Rejected: it duplicates the indicator and
  reintroduces the manual controls the redesign removes.

## Risks

- The pending `capture-settings` change (not yet archived) adds an "Automatic
  capture on launch" requirement that still mentions the Record surface and a
  manual start control. When these changes are archived, that requirement and
  this change's "Persistent capture status indicator" will need reconciliation.
  No runtime conflict exists today because neither is archived.

## Migration

No data migration. Settings and transcripts are unchanged.
