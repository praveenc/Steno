## Context

- `SummarizationCoordinator.backfill` guarded `enabled` only, so Manual mode (enabled, not automatic) backfilled.
- `runPipeline` returned at `guard settings.enabled` before its `log` helper existed, so an Off run left no trace.
- `RootView` starts backfill from `.task`, and the window's view tree is rebuilt on each reopen; `AppModel` lives for the process.

## Goals / Non-Goals

**Goals:**

- Manual and Off never summarize without a user action.
- One backfill per launch.
- Every Summarize press gets a visible answer.

**Non-Goals:**

- Moving backfill out of `RootView`, or changing the automatic-on-end trigger.
- Hiding the Summarize controls when off.

## Decisions

### Backfill guard on the app model

`AppModel.backfill` sets a `didBackfill` flag, like `start()` sets `didStart`, but separately, since the window task can run before `start()`.
Alternative: move the call into `start()`.
Rejected: the `isRecording` wiring comment relies on backfill being callable before `start()`, and keeping the call site avoids a launch-order change.

### Off is answered by the pipeline and the controls

The pipeline sets `.skipped(offSkipReason)` and logs one `skipped` line, the same shape as `recordingSkipReason`, so every entry point (including Return on a row) gets the same answer.
The controls read one source of truth, `SummarizationSettingsModel.summariesOff` (`mode == .off`), and disable themselves with help text.
Return on a row with no summary still reaches the pipeline, so the Notes list shows a "Summaries are off" banner with Open Settings rather than ignoring the key.
Open Summary stays enabled when off; Re-summarize is disabled.

## Risks / Trade-offs

- The coordinator reads settings from disk and the controls read the settings model; both come from the same file, and the model writes it on every change.
