## Why

The Settings surface shows two summarization toggles: "Summarize meetings" and
"Summarize automatically when a meeting ends". Users cannot tell what the
difference is or how the two interact. In practice the first is a master switch
(when off, even a manual Summarize from the Notes tab does nothing) and the
second only controls whether summaries run automatically at session end. That
relationship is invisible, so two toggles read as redundant.

## What Changes

- Replace the two summarization toggles with a single three-mode control: Off,
  Manual, and Automatic, with a short line of helper text explaining the selected
  mode.
- No change to the underlying settings shape: the mode maps to the existing
  enablement and automatic-on-end values, so persistence and the pipeline are
  unchanged.

## Capabilities

### Modified Capabilities
- `summarization-settings`: the two enablement toggles become one three-mode
  control (Off, Manual, Automatic) that maps to the same persisted values.

## Impact

- `SummarizationSettingsModel` gains a `SummarizationMode` enum and a `mode`
  computed property that reads and writes the existing `enabled` and
  `automaticOnEnd` values. The `isEnabled` and `isAutomaticOnEnd` accessors
  remain for compatibility.
- `SettingsView` replaces the two toggles with one picker bound to `mode`, plus
  helper text. No other section changes.
- No change to the summarization pipeline, the settings file format, or on-disk
  artifacts.
