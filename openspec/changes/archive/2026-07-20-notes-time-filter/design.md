## Context
The Notes surface already lists meetings most recent first, groups them into
weekly sections, shows each meeting's start time, and filters by a free-text
search. The grouping and search live in a pure, nonisolated static
`NotesBrowserModel.group(_:matching:now:calendar:)` that is unit tested without
files or a live clock. The goal is to make a growing list navigable without
disturbing that tested core.

## Decisions
- Model the window as a small `NoteTimeWindow` enum (thisWeek, thisMonth, all)
  rather than free dates, matching the three buttons the user asked for and
  keeping the picker simple.
- Filter with a separate pure, nonisolated static `filter(_:window:now:calendar:)`
  and compose it before `group` inside `sections()`, rather than folding the
  window into `group`. This leaves the existing `group` and its tests untouched,
  keeps each helper single-purpose, and makes the window independently testable.
- Use half-open calendar intervals (`dateInterval(of:)`) for the week and month,
  so a meeting exactly at a boundary lands in exactly one window. `.all` returns
  every entry unchanged.
- Default the window to All, so opening Notes shows the same list as before; the
  user opts into narrowing. The picker default never hides older meetings by
  surprise.
- Keep the meeting counts in the view (`section.entries.count` for the per-week
  header count; the sum of the visible sections' entries for the stat line). They
  are pure derivations of already-tested data, so they need no model change or
  separate tests.

## Empty states
- When a search yields nothing, keep the existing search no-results state.
- When a window (with no active search) hides every meeting, show a distinct
  empty state that names the window and points at All, so the user is not left
  with a blank list wondering why.
