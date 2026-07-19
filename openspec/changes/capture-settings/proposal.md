## Why

Steno only starts watching for a meeting after the user opens the Record tab and
clicks Start Watching, and it stops watching the moment the user switches to
another tab. Because the whole point of the app is to capture active meetings, a
meeting can be missed entirely if the user forgot to click, or simply left the
window on the Notes or Settings tab. Capture must run from launch and keep
running regardless of the visible surface.

Separately, when a meeting ends Steno waits a fixed 90 seconds (the leave and
rejoin grace window) before finalizing the transcript. That is longer than
needed for a typical reconnect and is not adjustable. The default should be 60
seconds and the user should be able to tune it.

## What Changes

- Steno starts watching for meetings automatically on launch, guarded by the
  Accessibility permission: if permission is not granted it lands on the
  needs-permission state instead of spinning.
- Watching is hoisted above the tabs so it keeps running when the user switches
  to Notes or Settings, and summarize-on-end keeps firing regardless of the
  visible tab.
- A new Settings "Capture" section adds a "Start watching on launch" toggle
  (default on) and a stepper for the post-meeting grace window (30 to 180
  seconds, step 15, default 60).
- The grace window default drops from 90 to 60 seconds and becomes a persisted,
  live-applied setting.

## Capabilities

### Modified Capabilities
- `meeting-capture`: capture now begins on launch and persists across surfaces,
  and the leave and rejoin grace window is user configurable with a 60 second
  default.

## Impact

- New `CaptureSettings` value type and `CaptureSettingsModel`, persisted to
  `capture-settings.json` next to the summarization settings file.
- New `AppModel` owns the capture engine, the summarizer, and the capture
  settings for the app's lifetime, and performs one-time launch wiring
  (permission check, notification prep, grace window apply, auto-start).
- `RootView` holds the `AppModel`, wires the engine's saved-transcript signal to
  the summarizer at the shell level, and passes the shared models down. The
  Record surface no longer creates or stops the engine, so switching tabs no
  longer halts capture.
- `SessionCoordinator` and `CaptureEngine` default the grace window to 60
  seconds; the engine gains a live setter used by the settings model.
- `SettingsView` gains a Capture section. No change to the summarization
  pipeline or on-disk transcript and summary artifacts.
