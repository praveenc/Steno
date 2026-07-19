## Why

A summary is written to disk the moment a meeting ends, but the app gives no way to see it. The status and last-saved chip live only on the Record surface and vanish the moment the user navigates away, so there is no path back to an already-recorded meeting to open its summary or run one. The Notes surface is still a placeholder. This change makes recorded meetings and their summaries reachable at any time.

## What Changes

- Build out the Notes surface (today a placeholder) as a list of recorded transcripts, most recent first, each showing its title, platform, date, and whether a summary exists.
- Add a per-row Summarize action that runs the same best-effort summarization pipeline and refreshes the row when it finishes.
- Add per-row actions to reveal the transcript file and open its summary when present.
- Show an empty state that teaches when no meetings have been recorded yet.

## Capabilities

### New Capabilities
- `notes-browser`: browse recorded transcripts and their summary status from the Notes surface, and summarize or open any of them, so summaries are reachable after leaving the Record surface.

## Impact

- Replaces the `NotesView` placeholder with a real list, backed by a testable `NotesBrowserModel` that lists transcripts, derives context from each filename, and reports summary status.
- Reuses the existing summarization pipeline: the Notes surface holds a `SummarizationCoordinator` and calls its serialized summarize entry, so summarization stays single-flight and best-effort with no duplicate logic.
- Adds two thin read helpers to `SummarizationCoordinator` (`hasSummary(forTranscript:)` and `summaryURL(forTranscript:)`) so the browser reads status from the same summary store the pipeline writes to, keeping them consistent.
- No change to capture or to the summarization pipeline behavior. This is a read-and-trigger surface over artifacts that already exist on disk.
- Full notes-vault (the Obsidian vault layout, indexing, and linking) remains deferred; this is a slim browser over the raw transcript and summary files.
