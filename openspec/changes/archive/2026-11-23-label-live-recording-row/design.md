## Context

`TranscriptWriter` creates the session's file on the first caption, so the transcript exists from the start of the meeting.
`NotesBrowserModel.scan` lists every `.txt` in the transcripts folder and titles a row from the note, the sidecar, or the file name; the sidecar is written only at finalize, so a live transcript's title is the file's meeting identifier.
`CaptureEngine` already knows the live file (`writer.url`) and session (`activeSession`), and `AppModel` owns both the engine and the shared `SummarizationCoordinator` that the list uses.
Every summarize path goes through `SummarizationCoordinator.summarize(url:context:)` and then `runPipeline`, which already logs a skip for a too-short transcript.

## Goals / Non-Goals

**Goals:**

- No path can summarize the meeting being recorded.
- The list shows that meeting as recording, with its real title, and leaves it out of No summary.

**Non-Goals:**

- Hiding the row (the user chose to keep it, so Quick Look of the live transcript stays one click away).
- Live-updating the row's line count or duration during the meeting.

## Decisions

- **The engine publishes the live transcript URL; `AppModel` passes it to the list and the coordinator as a closure.**
  `CaptureEngine.recordingURL` is `writer?.url` while a session is active.
  The list reads `AppModel`'s engine directly when rendering, so the row updates the moment recording starts or ends without a rescan.
  The coordinator takes an injected `isRecording: (URL) -> Bool`, defaulting to false, so its tests and other callers are unaffected.
  The list takes a `recordingProvider` closure that reads the engine, so `entries` marks the live row through Observation without a rescan.
  URLs are compared after resolving symlinks: a directory listing returns `/private/var/...` paths, and the writer's URL may not, which a first test run caught.
  Alternative: mark the file (a lock file or extended attribute) and have the scan read it; it lost because the state already lives in memory and a stale marker after a crash would hide a real meeting.
- **The guard sits in `runPipeline`, after the enablement check and before reading the file.**
  That is the one place every trigger passes, and the skip is logged like the too-short case, with the reason "Meeting is still being recorded".
  Alternative: guard only the UI actions; it lost because backfill runs at launch and would still summarize a meeting already in progress.
- **The row's title comes from the live session when it is real.**
  `TitleHygiene.isReal` already defines a real title; otherwise the file-derived title stands, as for any untitled meeting.
- **Stats and the filter treat the live entry as not unsummarized.**
  `NotesBrowserModel.stats(for:recording:)` and `withoutSummaries(_:recording:)` take the live URL; with nil they behave as today.

## Risks / Trade-offs

- [A refresh is needed for the row to appear at all] → Unchanged: the list already refreshes on Refresh, a finished summary, and a saved transcript; the label applies to whatever is listed.
- [A manual Summarize on the live row was a way to get an early draft] → Removed on purpose; the meeting-end trigger summarizes the full transcript.
