## Context

Capture writes transcripts to `~/Library/Application Support/Steno/transcripts` with self-describing names (`{Platform}_{meetingId}_{YYYY-MM-DD_HH-MM-SS}.txt`). Summarization writes one `{stem}.summary.md` per transcript to the summaries directory. `SummaryStore` already answers `hasSummary(forTranscript:)` and `summaryURL(forTranscript:)`, and `MeetingContext.fromTranscript(url:)` derives a title, platform, and date from a filename. The Record surface triggers and shows summarization, but only transiently: its state is lost on navigation, and the Notes surface is a placeholder.

## Goals

- See every recorded meeting and whether it has a summary, at any time.
- Summarize or re-summarize any recorded meeting from one place.
- Open a transcript or its summary directly.

## Non-Goals

- The Obsidian vault layout, index, backlinks, or note formatting. That is the full notes-vault change; this is a slim browser over the existing files.
- Editing or deleting transcripts and summaries.
- Searching or filtering the list. Deferred to a later slice.

## Decisions

### Read status through the coordinator, not a second store
The Notes surface holds a `SummarizationCoordinator` (the same type the Record surface uses) and reads summary status through two new pass-through helpers on it (`hasSummary`, `summaryURL`). This guarantees the browser checks the exact summaries directory the pipeline writes to, even when a settings override changes it, without duplicating path-resolution logic.

### Trigger through the existing serialized entry
A per-row Summarize calls the coordinator's serialized `summarize(url:context:)` and awaits it, then refreshes the list. This keeps summarization single-flight and best-effort (unchanged behavior) and updates the row's status only after the file is actually written.

### Derive rows from filenames, sorted most recent first
Each row's title, platform, and date come from `MeetingContext.fromTranscript`. Rows are sorted by parsed start date descending so the latest meeting is on top. A transcript whose name does not parse still lists (with a fallback title and its file date), so nothing is hidden.

### Keep the logic in a testable model
A `@MainActor @Observable NotesBrowserModel` owns listing, row building, status, and the summarize trigger; `NotesView` is a thin list. The row-building and status logic is unit tested against a temporary transcripts directory and a coordinator wired to a temporary summaries directory, with no network.

## Open Questions

- Whether to auto-refresh when a summary completes elsewhere (for example, an automatic-on-end run started from the Record surface). This change refreshes on appear and after a Notes-initiated summarize; live cross-surface refresh is deferred.
