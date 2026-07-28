## Context

The capture status is a pure function of the engine state: `CapturePillState.derive(...)`
produces `.needsPermission`, `.notWatching`, `.watching`, or `.recording(title:startedAt:)`,
and it already exposes `label`, `dotColor`, `caption`, and `helpText`. The Notes header and the
toolbar indicator both render this state and open the shared `CaptureDetailPopover`. The
lifecycle triggers (start on launch, resume on activation) live in the always-mounted
`RootView`.

SwiftUI's `MenuBarExtra` scene adds a menu bar item. With `.menuBarExtraStyle(.window)` its
content is a popover-like panel that can host arbitrary SwiftUI views, which suits a status
panel with actions. The macOS target is 26, so `MenuBarExtra` is available.

## Goals

- An always-present menu bar icon whose glyph reflects the capture state at a glance.
- A popover with the live status and the handful of actions that make sense from the menu bar.
- Keep one derivation of the status; do not fork the state logic for the menu bar.
- Keep the dock icon and main window; the menu bar item is additive.

## Decisions

### Decision: Derive the menu bar icon name from `CapturePillState`

Add a `menuBarSymbol` computed property to `CapturePillState` returning an SF Symbol name per
state (for example `dot.radiowaves.left.and.right` while watching, `record.circle` while
recording, `exclamationmark.triangle` when permission is missing, `pause.circle` when not
watching). This keeps the icon a pure, unit-tested function of the state, consistent with how
`label`/`dotColor` are already derived, and lets the `MenuBarExtra` label stay a thin view.

Rationale: one source of truth for "what state are we in and how is it shown," reused by the
Notes header, the toolbar indicator, and the menu bar.

### Decision: `MenuBarExtra` with a window-style panel, not a menu

Use `MenuBarExtra("Steno", ...) { MenuBarView(model:) }.menuBarExtraStyle(.window)`. A window
panel can render the brand mark, the live status face with a `TimelineView` timer, and real
buttons, matching the app's look. A plain `.menu` style is limited to menu items and cannot
show the pulsing status or a live timer well.

### Decision: A dedicated `MenuBarView`, reusing the model and the status derivation

Add `MenuBarView` in StenoCore over the shared `AppModel`. It shows the derived status and
these actions: Open Steno (bring the main window forward), Summarize Last Transcript (enabled
when there is a last saved transcript), Show Transcripts Folder, and Settings (select the
in-window Settings surface and bring the window forward). It does not offer a manual capture
start, matching the indicator contract. Opening the window uses `NSApplication.shared`
activation plus bringing the key window to front; selecting Settings sets `model.surface`.

Rationale: reuses the one model and the one status derivation; the menu bar becomes another
presentation, not a parallel implementation.

### Decision: Keep the dock icon and window; do not make Steno menu-bar-only

Steno has a real main window (Notes, Settings) that is the primary surface. The menu bar item
is a secondary, always-present affordance, not a replacement. The app is not switched to
`LSUIElement` (agent) mode, so the dock icon and standard window behavior stay. This is the
lowest-risk change and matches how most capture tools layer a menu bar item on top of a
windowed app.

## Risks / Trade-offs

- Bringing the main window forward from a menu bar action is the one piece that reaches into
  AppKit (`NSApplication`/`NSWindow`), since SwiftUI has no first-class "focus my WindowGroup"
  from a second scene on this target. Mitigation: a small, well-contained activation helper;
  if no window exists (all closed), it is a no-op that at least activates the app.
- A second scene means the status now renders in three places (Notes header, toolbar, menu
  bar). Mitigation: all three read the same derived state and open the same detail popover, so
  there is no duplicated logic, only three thin presentations.

## Migration / Rollout

Pure additive UI, no data or settings migration. Rebuild and reinstall the bundle for the menu
bar item to appear.
