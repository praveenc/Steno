## Context
Slice 1 relocated Steno's data to `~/.steno`. Notes were still machine-named
`<stem>.summary.md` files with no metadata. This slice makes notes
Obsidian-native and lets the user keep them in a vault.

## Goals
- Obsidian-friendly note files: dated filename, YAML frontmatter, readable body.
- Keep exactly one note per transcript, found reliably even though the filename
  is no longer derivable from the transcript.
- Optional Obsidian vault as the notes destination, chosen in onboarding and
  changeable in Settings.

## Decisions

### Note filename and frontmatter
A note is `YYYY-MM-DD <Title>.md`. The date prefix sorts chronologically in
Obsidian; the title is sanitized for filesystem-hostile characters and capped in
length. Frontmatter records `title`, `date`, `platform`, `source`, and `people`.
`source` is the transcript filename and is the stable lookup key. `people` comes
from the summary participants and is omitted entirely when there are none. The
body is the existing deterministic `SummaryMarkdownRenderer` output, so the H1
title still leads the body.

### Lookup by source, not by name
Because the friendly filename cannot be recomputed from a transcript, Steno finds
a transcript's note by scanning the notes directory and matching each note's
frontmatter `source` against the transcript filename. `SummaryStore` builds an
index of `source -> (url, title)` in one pass, which the browser reuses for
status, title, and opening, and which the pipeline reuses to skip transcripts
that already have a note.

### One note per transcript
On re-summarize, the target filename is recomputed from the (possibly new) title.
The write overwrites the target, and if the transcript already had a note at a
different name, the stale file is removed, so there is always exactly one note
per transcript. A same-day, same-title collision with a different transcript is
disambiguated with an HHmm suffix.

### Live destination resolution
The coordinator resolves the notes directory on demand from settings (vault path,
then the legacy summaries override, then the default folder), rather than fixing
it at construction. Choosing a vault therefore takes effect for the next note
without a relaunch. A configured vault stores notes in its `Steno` subfolder.

### Migration
The six existing `<stem>.summary.md` files are converted once to the new format:
their existing body is kept verbatim, frontmatter is prepended (title from the H1,
date and platform from the paired transcript filename, people parsed from the old
Participants section), and the file is renamed to `YYYY-MM-DD <Title>.md`.

## Risks
- A hand-edited note that drops or corrupts its `source` frontmatter becomes
  unlinked from its transcript and reads as unsummarized. Acceptable: the note
  file is still present and openable in the vault.
