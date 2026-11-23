## 1. Spec

- [x] 1.1 Modify "Contextual meeting actions", add "Recording meeting in the list" (notes-browser) and "Never summarize the meeting being recorded" (transcript-summarization)
- [x] 1.2 `openspec validate label-live-recording-row --strict`

## 2. Reproduce

- [x] 2.1 The `notes-recording` snapshot, refreshed during the meeting, shows the live transcript as "m-1" with Summarize and counts it in No summary 4

## 3. Tests first

- [x] 3.1 Coordinator: a transcript reported as recording is skipped (no note, skipped log line with the recording reason) by `summarize` and by `backfill`; the same transcript summarizes once it is no longer recording
- [x] 3.2 List model: stats and the no-summary filter leave out the recording entry; the live title replaces the file-derived one only when real
- [x] 3.3 Engine: `recordingURL` is the writer's file while capturing and nil after finalize
- [x] 3.4 Render: the `notes-recording` snapshot renders the recording row

## 4. Code

- [x] 4.1 `CaptureEngine.recordingURL`
- [x] 4.2 Coordinator `isRecording` guard in `runPipeline`, wired from `AppModel` with a symlink-resolved comparison
- [x] 4.3 List: recording row (label, no summarize in row, menu, primary, accessibility), live title, stats and filter
- [x] 4.4 Fault-inject the pipeline guard, the path comparison, the stats exclusion, and the filter exclusion; each fails its test

## 5. Verify and ship

- [x] 5.1 Build warning-free; 478 tests green; snapshot after shows the Recording row with the live title and No summary 3
- [x] 5.2 No em dash or en dash in touched files
- [x] 5.3 Archive, commit, merge, bundle and install (install follows the merge)
