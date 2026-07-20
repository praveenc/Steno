## Context

A transcript file name is `{Platform}_{meetingId}_{timestamp}.txt`. The list
derives its row title from the meeting id, which is opaque, or "Untitled
meeting" when there is no id. The summary model already returns a human title,
and `SummaryMarkdownRenderer` writes it as the summary's first H1 heading, so
the good title already exists on disk once a meeting is summarized.

## Decision

In `NotesBrowserModel.refresh()`, when a meeting has a summary, read the first
H1 heading from its summary file and use it as the row title. Keep the
file-derived title when there is no summary, when the file cannot be read, or
when the heading is empty or a generic label (via `TitleHygiene`).

Extraction is a pure function over Markdown text so it is unit tested without
files. Reads are best-effort (`try?`); a read failure keeps the file-derived
title.

## Alternatives considered

- Renaming the transcript file to the generated title: churns file names and
  risks losing the meeting id and timestamp that other stages rely on.
- Persisting the title in a sidecar or frontmatter: redundant, since the
  rendered summary already carries the title as its heading.
