## Why

The Notes surface lists every recorded meeting in one flat list, newest first,
with only a small date line under each title. As meetings accumulate this
becomes a long unbroken scroll with no landmarks, and when every title reads
"Untitled meeting" the date line is the only thing that tells rows apart. There
is also no way to filter the list, so finding a specific past meeting means
scrolling and squinting.

## What Changes

- Group listed meetings into per-week sections, newest week first, so the list
  gains scannable landmarks. Each section header shows a relative label for the
  current and previous week ("This Week", "Last Week"), the week's date range,
  and the week number as a secondary detail.
- Add a search field over the Notes list that filters meetings by title and
  platform, with a no-results state when nothing matches.
- No change to what a row shows or to the summarization pipeline. This is a
  presentation change over the same entries.

## Capabilities

### Modified Capabilities
- `notes-browser`: meetings are now grouped by week and filterable by search, on
  top of the existing browse, status, summarize, and open behavior.

## Impact

- `NotesBrowserModel` gains a pure, testable grouping function that filters
  entries by a query and buckets them into weeks using the user's calendar,
  producing sections with a relative or date-range title and a week-number
  subtitle. The existing `entries` list and its most-recent-first order are
  unchanged.
- `NotesView` renders the entries as `List` sections instead of a flat list and
  adds a `searchable` field, plus a no-results state. Row layout and actions are
  unchanged.
- No change to capture, to summarization, or to on-disk artifacts.
