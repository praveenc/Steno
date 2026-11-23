## Why

While Steno records a meeting, the transcript it is writing is a file in the transcripts folder like any other, so the Notes list shows it as an ordinary meeting.
The row reads the file's meeting identifier ("m-1" in the snapshot; the capture capsule shows "Q4 planning with platform leads"), offers Summarize, and counts toward No summary.
Pressing Summarize or Return on the row, or a launch-time backfill during a meeting, runs the pipeline on the partial transcript and writes a partial note (seen 2026-10-27).
The meeting-end trigger later re-summarizes the full transcript, but only when automatic summaries are on; in manual mode the partial note stays the meeting's record.
The snapshot `notes-recording` reproduces it once the list refreshes during the meeting, which the Refresh button, a finished summary, or a relaunch all do.

## What Changes

- The list knows the transcript Steno is writing and labels that row Recording, with a red dot like the capture capsule, in place of Summarize.
- That row offers no summarize action from any path (row, context menu, Return, double-click, accessibility); Quick Look and Reveal stay.
- The row shows the live session's title when it is real.
- The No summary figure and filter leave it out.
- The coordinator refuses the live transcript whatever triggered the run, so backfill or a future trigger cannot write a partial note; the attempt is logged as skipped.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `notes-browser`: "Contextual meeting actions" gains the recording row; a new "Recording meeting in the list" requirement covers its title and the no-summary counts.
- `transcript-summarization`: a new "Never summarize the meeting being recorded" requirement.

## Impact

- `Sources/StenoCore/Summarize/NotesBrowserModel.swift`: the recording transcript and title the list is given, and the stats and filter.
- `Sources/StenoCore/Surfaces/NotesView.swift`: the row, context menu, primary action, and accessibility actions.
- `Sources/StenoCore/Summarize/SummarizationCoordinator.swift`: a recording-transcript guard in the pipeline.
- `Sources/StenoCore/AppModel.swift`: wiring from the capture engine to both.
- Tests in `NotesBrowserModelTests`, `SummarizationCoordinatorTests`, `SurfaceRenderingTests`, and the `notes-recording` snapshot.
