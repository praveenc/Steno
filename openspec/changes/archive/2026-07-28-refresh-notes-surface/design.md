## Context

The capture status is derived by `CapturePillState.derive(phase:isPolling:session:)` and
formatted by `CaptureTiming.elapsed(from:to:)`, both pure and unit tested in
`AppShellTests`. The view layer (`CaptureStatusPill`) wraps that state in a button that
pulses a dot, shows a label or the recording face, and opens `CaptureDetailPopover`. The
pill also owns two lifecycle triggers that must run for the app's whole life: `model.start()`
on appear and `model.refreshAndResume()` on `NSApplication.didBecomeActiveNotification`.

`RootView` pins the pill to the bottom of the sidebar with `.safeAreaInset(edge: .bottom)`.
`NotesView` is the detail pane for the Notes surface and already hosts a top bar
(`.safeAreaInset(edge: .top)`) and a bottom status bar for summarization.

## Goals

- Make the live capture status the visual anchor of the Notes surface: a header with the
  pulsing state icon, label, and, while recording, the meeting title plus a running timer.
- Preserve the "visible and reachable from every surface" contract without duplicating
  logic or breaking the lifecycle triggers.
- Improve the Notes list's visual quality without changing its behavior or data.
- Show the app's own brand mark in-app.

## Decisions

### Decision: Split the pill into a face, a detail popover, and three host presentations

The current `CaptureStatusPill` couples four concerns: the derived state, the visual face,
the detail popover, and the lifecycle triggers. Extract the face (`CaptureStatusFace`) and
keep the detail popover (`CaptureDetailPopover`) as reusable views over `AppModel`, then
provide three thin hosts:

- `NotesStatusHeader`: the prominent header on the Notes surface. Icon + label while
  watching; title + live timer while recording. Opens the detail popover on click.
- `CaptureToolbarIndicator`: a compact pulsing dot (plus the timer while recording) placed
  in the window toolbar via `.toolbar`, so the status is present on Settings too. Opens the
  same detail popover.

Rationale: one derivation, one detail view, two presentations. No behavior forks.

### Decision: The lifecycle triggers move to the always-mounted shell

Today the pill owns `model.start()` (onAppear) and `refreshAndResume()` (didBecomeActive).
If the status header lived only on Notes, switching to Settings would unmount it and the
did-become-active resume would stop firing. The triggers therefore move to `RootView`,
which is mounted for the app's whole life:

- `RootView.onAppear { model.start() }` (idempotent; `start()` already guards with `didStart`).
- `RootView.onReceive(didBecomeActive) { model.refreshAndResume() }`.

The toolbar indicator and the Notes header become pure status views with no lifecycle side
effects. This is strictly safer than the status quo, where the triggers depended on the
pill staying mounted.

### Decision: Keep from-every-surface reachability via a toolbar indicator, not a duplicate pill

The `meeting-capture` spec requires the indicator be "visible from every surface." Moving the
primary status to the Notes header alone would violate that on Settings. Rather than keep a
second full pill, a compact toolbar dot (with the timer while recording) preserves the
guarantee cheaply and is native to macOS windows. It opens the same popover, so there is no
second detail implementation. The spec's location language is updated to reflect a Notes
header plus a toolbar indicator instead of a sidebar pill.

### Decision: Draw the brand mark in SwiftUI, not ship a bundled image

`AppIcon.svg` is a rounded-rect speech bubble with a five-bar waveform. Re-expressing that as
a small SwiftUI `Shape`/`Canvas` view (`BrandMark`) avoids adding an asset catalog or
`Bundle.module` resource plumbing to the package (there is none today), keeps the mark crisp
at any size, and lets it adopt the app's accent color. It is used at a small size in the
Notes empty state and, optionally, the status header. The bundle icon is untouched.

### Decision: Notes redesign is presentation-only

Row content (title, platform, date, duration, summary state, actions) and the weekly
sectioning are unchanged. The redesign changes spacing, typography, the status badge, the
section header, and the empty state. No data model, no `NotesBrowserModel` change. This keeps
the existing `NotesBrowserModelTests` valid and avoids editing tested logic for looks.

## Risks / Trade-offs

- Moving the lifecycle triggers to the shell is the one behavior-adjacent change. Mitigation:
  `start()` is already idempotent, and the shell is always mounted, so the resume-on-activate
  path is more robust than before, not less. Covered by keeping the existing wiring tests and
  by manual verification that watching resumes after the app is backgrounded and refocused.
- A toolbar indicator is smaller than the old pill. Mitigation: the prominent presentation is
  now the Notes header; the toolbar dot is the secondary, always-present affordance, which is
  the same role the sidebar pill played on non-Notes surfaces.

## Migration / Rollout

Pure UI change, no data or settings migration. Ships behind no flag. The bundle must be
rebuilt and reinstalled (per repo practice) for the running app to pick up the new layout.
