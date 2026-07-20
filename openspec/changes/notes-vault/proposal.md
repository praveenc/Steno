## Why
Today Steno writes one summary file per transcript named `<stem>.summary.md` in
`~/.steno/summaries`. The name is machine derived and the file carries no
metadata, so the notes do not sit well inside an Obsidian vault and can only be
found by their transcript stem. Users who keep an Obsidian vault want their
meeting notes to live there as dated, frontmatter-tagged Markdown alongside the
rest of their notes.

## What Changes
- Notes become Obsidian-native: each note is `YYYY-MM-DD <Title>.md` with a YAML
  frontmatter block recording `title`, `date`, `platform`, `source` (the
  transcript filename, which is the stable lookup key), and `people` (the
  participants). The body below the frontmatter is the same deterministic
  summary Markdown as before.
- The note for a transcript is found by scanning the notes directory for the
  note whose frontmatter `source` matches the transcript filename, since the
  friendly filename is no longer derivable from the transcript.
- Onboarding gains a step that lets the user store notes in an Obsidian vault
  (Steno writes into a `Steno` subfolder of the chosen vault) or keep them in
  Steno's own folder.
- Settings gains a Notes storage section to change the vault, or revert to
  Steno's folder, at any time.
- A new `notesVaultPath` setting records the chosen vault; when unset, notes
  fall back to the existing summaries directory.

## Impact
- Affected specs: notes-browser, onboarding-setup
- Affected code: SummaryStore, SummarizationCoordinator, NotesBrowserModel,
  NotesView, SummarizationSettings, SummarizationSettingsModel, OnboardingModel,
  OnboardingView, SettingsView, plus a new NoteFile format helper.
- The six existing `<stem>.summary.md` files are converted to the new format as
  a one-time data migration.
