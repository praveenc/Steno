## Why

Steno only exists as a main window. Once the window is closed or hidden behind other apps,
there is no at-a-glance way to see whether Steno is watching or recording, and no quick way to
bring the app back or reach the last transcript. Comparable capture tools (for example
NoteBuddy) live in the macOS menu bar: a small status icon that is always present, with a
popover for status and quick actions. Steno should do the same, so the capture state is
visible and the app is reachable without hunting for its window.

## What Changes

- Add a menu bar item (a `MenuBarExtra`) that is always present while the app runs. Its icon
  reflects the capture state at a glance: needs-permission, not watching, watching, or
  recording.
- The menu bar item opens a compact popover showing the same capture status the Notes header
  shows (state, and while recording the meeting title and a running timer), plus quick
  actions: open the main Steno window, summarize the last transcript, reveal the transcripts
  folder, and open Settings.
- The app keeps its dock icon and main window; the menu bar item is additive, not a
  replacement. Closing the window does not quit the app while the menu bar item is present.

## Impact

- Affected specs: `app-shell` (a new requirement for the always-present menu bar status item).
- Affected code: `StenoApp` (add the `MenuBarExtra` scene), a new `MenuBarView` in StenoCore
  built over the shared `AppModel`, and a menu-bar icon name added to the derived
  `CapturePillState` so the icon stays a pure function of the capture state (unit tested). No
  change to the capture engine, the summarizer, or persisted data.
