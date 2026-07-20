## Why

Summaries produced in the background never reach the Notes list on their own.
The Notes surface builds its own summarization coordinator, separate from the
one the app uses for automatic summaries and backfill, so when an automatic run
finishes the list keeps showing "no summary" until the user presses Refresh.
The status banner has the same split brain: it reflects the Notes surface's own
coordinator, not the runs the app actually performs.

## What Changes

- The app owns one Notes browser model wired to the shared summarization
  coordinator and the engine's real transcripts directory, and injects it into
  the Notes surface. The list and the app now agree on summary status and share
  one status banner.
- The Notes list refreshes automatically when an automatic (session-end or
  backfill) summarization completes, and when a newly captured transcript is
  saved, so a summary or a new meeting appears without a manual refresh.
- No change to the summarization pipeline, to capture, or to on-disk artifacts.
  The manual Refresh control stays.

## Capabilities

### Modified Capabilities
- `notes-browser`: the list now stays current with background activity and
  shares one summarization coordinator with the app, on top of the existing
  browse, status, summarize, open, group, and search behavior.

## Impact

- `AppModel` gains a shared `NotesBrowserModel`, wired to `engine`'s transcripts
  directory and the app `summarizer`, and refreshes it when a transcript is
  saved.
- `RootView` injects the shared model into `NotesView` and refreshes the list
  when the shared coordinator's status reaches "done".
- `NotesView` no longer builds its own model or coordinator; it renders the
  injected one.
- No change to capture or to summarization behavior.
