## Context

The Notes surface owned its own `NotesBrowserModel.makeDefault()`, which builds a
private `SummarizationCoordinator`. The app's automatic summaries and backfill
run on `AppModel.summarizer`, a different instance. The two never exchange
signals, so a background summary completes on one coordinator while the list
watches another, and the list only updates on `.onAppear` or after a manual run.

## Decision

Give `AppModel` a single `NotesBrowserModel` wired to the engine's transcripts
directory and the shared `summarizer`, and inject it into `NotesView`. Drive
list refreshes from the always-mounted shell:

- On the shared coordinator's status reaching `.done`, refresh the list.
- On a newly saved transcript, refresh the list, so a new meeting appears even
  when automatic summarization is off.

The refresh is idempotent, so the manual Refresh control and the `.onAppear`
refresh still work unchanged.

## Alternatives considered

- A status callback on the coordinator: more intrusive than an `onChange` in the
  always-mounted shell, and the shell already owns the other capture wiring.
- Refreshing inside `NotesView`: the view unmounts when another surface shows,
  so a background completion would be missed until the user returns.
