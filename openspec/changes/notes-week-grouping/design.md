## Grouping

Grouping is a pure function so it can be unit tested without the file system or a
live clock:

`static func group(_ entries: [NoteEntry], matching query: String, now: Date, calendar: Calendar) -> [NoteSection]`

- Filter: when the query is non-empty, keep entries whose title or platform
  contains it, case-insensitively.
- Bucket: for each entry, take `calendar.dateInterval(of: .weekOfYear, for:)` and
  group by the interval start. Because the model's `entries` are already sorted
  most recent first, entries stay in that order within a week.
- Order: sections are sorted by week start, newest first.

## Header

Each section carries a `title` and a `subtitle` so the view composes the header
without date logic of its own:

- The week containing `now` becomes title "This Week".
- The week before that becomes title "Last Week".
- Any other week uses the date range as its title, for example
  "Jul 12 to 18, 2026".
- The subtitle is the week number ("W29"). For the relative weeks it also carries
  the date range, so the exact dates stay visible.

Date formatting uses a `Date.FormatStyle` built from the injected calendar's
locale, calendar, and time zone, so tests are deterministic and production
follows the user's locale and first-day-of-week.

## View

`NotesView` renders `List { ForEach(sections) { Section(header) { rows } } }` and
adds `.searchable`. When the list is non-empty but a search matches nothing, it
shows `ContentUnavailableView.search`. The empty-vault state is unchanged.
