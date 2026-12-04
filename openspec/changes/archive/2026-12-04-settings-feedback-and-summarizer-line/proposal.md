## Why

Three things from the owner on 2026-12-04.
Settings save the moment they change, but nothing said so; notifications were enabled for Steno, yet changing the wait showed none, since Steno's notifications are for meetings only.
Nothing named which provider and model write the summaries outside the AI Provider page.
The toolbar's "Watching for meetings" dot slid in from outside its capsule.

## What Changes

- A "Saved" mark beside the Settings section picker for two seconds after any change; the launch write-back does not show it; still no system notification.
- A "Summaries are written by" row in the Summaries section, and a "Summarizing with" line at the end of the capture detail popover.
- The watching dot's halo is drawn from the clock; the dot never moves.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `summarization-settings`: adds Saved confirmation and the named summarizer.
- `meeting-capture`: Persistent capture status indicator keeps its live dot in place.

## Impact

- New `Sources/StenoCore/Surfaces/SavedIndicator.swift`, `Sources/StenoCore/Summarize/SummarizerLine.swift`.
- `CaptureSettingsModel`, `SummarizationSettingsModel`: `onSaved` after a user change, not after the launch write-back.
- `AppModel`, `SettingsView`, `CaptureStatusPill` (`PulsingDot`, the detail popover).
- New tests: `SavedIndicatorTests`, `SummarizerLinePropertyTests`, `PulsingDotTests`; snapshot `settings-general-saved`.
