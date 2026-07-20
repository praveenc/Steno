## Why

The Notes list shows each meeting's title from its transcript file name, which
carries only the platform, an opaque meeting id, and a timestamp. For scheduled
meetings the id is a number; for ad hoc meetings there is often no id at all and
the row reads "Untitled meeting". Rows are hard to tell apart, which is exactly
the problem the week-grouping change noted. Meanwhile the summarization model
already produces a human title for every meeting and Steno writes it as the
summary's first heading, but the list never uses it.

## What Changes

- When a meeting has a summary, the Notes list SHALL show the summary's generated
  title in place of the file-derived identifier.
- The list falls back to the file-derived title when no summary exists yet, or
  when the generated title is empty or a generic label.
- No change to the summarization pipeline, to the rendered summary format, or to
  on-disk artifacts. This reads the title that is already written.

## Capabilities

### Modified Capabilities
- `notes-browser`: a listed meeting's displayed title now prefers the generated
  title from its summary, on top of the existing browse behavior.

## Impact

- `NotesBrowserModel` reads the first level-one heading from a meeting's summary
  file and uses it as the row title when a summary exists and the heading is a
  usable, non-generic title; otherwise the file-derived title stands.
- Title extraction is a pure function over Markdown text, unit tested without
  files.
- No change to capture or to summarization behavior.
