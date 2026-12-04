## Why

An audit on 2026-12-04 found three summarization trigger bugs.
Manual mode still summarized at launch, because backfill checked only that summarization was enabled.
In Off mode every Summarize control stayed live, and a press did nothing: the pipeline returned with no status and no log line.
Backfill ran from the main window's task, so each reopen from the menu bar ran it again; each reopen added 12 "Transcript too short to summarize" lines to the summarization log.

## What Changes

- Backfill runs only in Automatic mode, and at most once per launch.
- A run while summaries are off shows and logs the skipped status "Summaries are off", and the Notes list shows it in a banner.
- Off disables every Summarize and Re-summarize control, with help text that says summaries are off; opening an existing summary still works.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `transcript-summarization`: Summarization triggers (backfill once per launch, Automatic mode only; Off says why).
- `summarization-settings`: Summarization controls (Off disables the Summarize controls; Manual never summarizes without a user action).

## Impact

- `SummarizationCoordinator`: `backfill` requires `automaticOnEnd`; `runPipeline` sets and logs `offSkipReason`.
- `AppModel.backfill`: a process-lifetime `didBackfill` guard, independent of `start()`.
- `SummarizationSettingsModel.summariesOff` and `offHelp`, read by `NotesView`, `CaptureStatusPill`, and `MenuBarView`.
- New tests: `SummarizationTriggerPropertyTests`; the coordinator's disabled test now expects the skipped status.
