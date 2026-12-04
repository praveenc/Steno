## Context

- The filter was `@State unsummarizedOnly` in `NotesView`, toggled only by the No summary tile; the Meetings tile was a non-interactive `StatTile`, and the sidebar binding changed the window but not the filter.
- Accessibility run against the installed build on 2026-12-04: press No summary, then the Meetings tile (role `AXUnknown`, no press action): the window title stayed `All Meetings – 12 meetings with no summary`; choosing All Meetings left it too.

## Goals / Non-Goals

**Goals:**

- Every visible way back to all meetings works: the Meetings tile and the sidebar.
- The two tiles read as one choice.

**Non-Goals:**

- Filters for Total time or Average; those tiles stay plain figures.
- A persisted scope across launches.

## Decisions

### The scope lives in the Notes model

`NotesBrowserModel.listScope` (`all` or `noSummary`) replaces the view's state, `ListScope.apply(to:)` does the filtering, and `libraryWindowChanged()` resets it from the sidebar binding.
Alternative: keep `@State` in the view and pass a reset closure to the sidebar.
Rejected: the view state is reachable only through the view, so neither the sidebar nor a test can set it.

### Meetings and No summary as a pair, not a toggle

Each tile selects its scope and never turns itself off, like a segment; the selected one shows a check.
Alternative: keep the toggle and make the x larger, or add a Show All button.
Rejected: the Meetings tile would still look clickable and do nothing.

## Risks / Trade-offs

- [The tiles are a custom control] → Each is a button with the selected trait and a hint, so VoiceOver reads which list is shown.
