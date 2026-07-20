## 1. Note format
- [x] 1.1 Add `NoteFile` with the friendly filename, YAML frontmatter rendering,
      and a frontmatter parser (source and title extraction).
- [x] 1.2 Change `SummaryStore` to write `YYYY-MM-DD <Title>.md` with
      frontmatter, find a transcript's note by scanning frontmatter `source`, and
      keep exactly one note per transcript on re-summarize.

## 2. Pipeline and browser
- [x] 2.1 Update `SummarizationCoordinator` to write the note from the summary,
      date, and platform, resolve the notes directory (vault, then override, then
      default) on demand, and expose a note index.
- [x] 2.2 Update `NotesBrowserModel` to resolve status, title, and the note URL
      from the scanned index.
- [x] 2.3 Point `NotesView` at the resolved note URL.

## 3. Vault setting
- [x] 3.1 Add `notesVaultPath` to `SummarizationSettings` (lenient decode,
      defaults, round-trip).
- [x] 3.2 Add vault get and set plus a destination label to
      `SummarizationSettingsModel`.

## 4. Onboarding and Settings
- [x] 4.1 Add a vault step to onboarding between the summaries and done steps.
- [x] 4.2 Add a Notes storage section to Settings.

## 5. Migration, tests, gates
- [x] 5.1 Convert the existing `<stem>.summary.md` files to the new format.
- [x] 5.2 Add and update tests; run the Swift build and tests, the dash lint, and
      openspec validate.
