## Why
As recorded meetings accumulate, the Notes list becomes a long scroll. Today the
only way to narrow it is a free-text search; there is no way to jump to recent
meetings, and no at-a-glance sense of how many meetings there are in a week or in
the current view. This makes finding a specific recent meeting slower than it
should be.

## What Changes
- Add a time-window filter at the top of the Notes surface with three options:
  This Week, This Month, and All. It narrows the listed meetings by their start
  time before the existing weekly grouping and search run. All is the default, so
  the current behavior is unchanged until the user narrows.
- Show a meeting count on each weekly section header, so the size of each week is
  visible at a glance.
- Show a single stat line above the list with the total number of meetings
  currently shown (after the window and any search are applied).

## Impact
- Affected specs: notes-browser (new time-window filter requirement; new meeting
  counts requirement).
- Affected code: NotesBrowserModel gains a NoteTimeWindow type, a pure static
  window filter, and a window parameter on sections(); NotesView gains the picker,
  the stat line, and a per-week count in the section header.
- No change to transcript or note formats; no new dependencies; the meeting start
  time already shown per row is reused for filtering.
