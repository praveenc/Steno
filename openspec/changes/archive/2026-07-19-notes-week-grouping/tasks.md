## 1. Proposal and spec

- [x] 1.1 Write proposal, design, and the notes-browser spec delta
- [x] 1.2 `openspec validate notes-week-grouping --strict` reports valid

## 2. Week grouping model

- [x] 2.1 Add a `NoteSection` value type (id, title, subtitle, interval, entries)
- [x] 2.2 Add a pure `group(_:matching:now:calendar:)` that filters and buckets by week
- [x] 2.3 Labels: "This Week" / "Last Week" for the current and previous week, else a date range; week number as a subtitle
- [x] 2.4 Sections newest week first; entries stay most recent first within a week
- [x] 2.5 Add `sections(matching:now:calendar:)` that groups the model's entries

## 3. Notes surface

- [x] 3.1 Render entries as `List` sections, one per week, with a composed header
- [x] 3.2 Add a `searchable` field bound to a search string
- [x] 3.3 Show a no-results state when a search matches nothing
- [x] 3.4 No em or en dashes in any UI string

## 4. Tests

- [x] 4.1 entries in the same week land in one section, most recent first
- [x] 4.2 the current and previous weeks are labeled "This Week" and "Last Week"
- [x] 4.3 an older week shows a date-range title and a week-number subtitle
- [x] 4.4 date range formats across month and year boundaries
- [x] 4.5 search filters by title and platform, case-insensitively, with a no-match result
- [x] 4.6 sections are ordered newest week first

## 5. Validation

- [x] 5.1 `swift build` succeeds with no new package dependency
- [x] 5.2 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` passes, including the new tests
- [x] 5.3 `openspec validate notes-week-grouping --strict` reports valid
- [x] 5.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 5.5 Rebuild the app bundle via `Scripts/bundle.sh`
