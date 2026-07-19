## 1. Proposal and spec

- [x] 1.1 Write proposal, design, and the notes-browser spec delta
- [x] 1.2 `openspec validate notes-browser --strict` reports valid

## 2. Coordinator read helpers

- [x] 2.1 Add `hasSummary(forTranscript:)` and `summaryURL(forTranscript:)` pass-throughs to `SummarizationCoordinator`

## 3. Notes browser model

- [x] 3.1 Add a `NoteEntry` value type (transcript URL, title, platform, date, hasSummary)
- [x] 3.2 Add a `@MainActor @Observable NotesBrowserModel` that lists transcripts and builds entries
- [x] 3.3 Sort entries most recent first and tolerate names that do not parse
- [x] 3.4 `refresh()` recomputes entries and their summary status
- [x] 3.5 `summarize(_:)` runs the coordinator pipeline and refreshes when it finishes
- [x] 3.6 `makeDefault()` wires the default transcripts directory and coordinator

## 4. Notes surface

- [x] 4.1 Replace the `NotesView` placeholder with a list of entries
- [x] 4.2 Each row shows title, platform, date, and a summary-status indicator
- [x] 4.3 Per-row Summarize, Reveal Transcript, and Open Summary (when present) actions
- [x] 4.4 A teaching empty state when no meetings have been recorded
- [x] 4.5 No em or en dashes in any UI string

## 5. Tests

- [x] 5.1 refresh lists only `.txt` transcripts and reports correct summary status
- [x] 5.2 entries are sorted most recent first
- [x] 5.3 a transcript whose name does not parse still lists with a fallback
- [x] 5.4 `summaryURL(for:)` resolves through the coordinator

## 6. Validation

- [x] 6.1 `swift build` succeeds with no new package dependency
- [x] 6.2 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` passes, including the new tests
- [x] 6.3 `openspec validate notes-browser --strict` reports valid
- [x] 6.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 6.5 Rebuild the app bundle via `Scripts/bundle.sh`
