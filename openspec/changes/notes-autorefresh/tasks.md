## 1. Share one Notes model and coordinator

- [x] 1.1 Add a shared `NotesBrowserModel` to `AppModel`, wired to the engine's
  transcripts directory and the app summarization coordinator.
- [x] 1.2 Inject the shared model into `NotesView`; remove its private model and
  coordinator.

## 2. Refresh the list on background activity

- [x] 2.1 Refresh the list when the shared coordinator's status reaches "done".
- [x] 2.2 Refresh the list when a newly captured transcript is saved.

## 3. Verify

- [x] 3.1 Notes model and the app share one coordinator (unit test).
- [x] 3.2 `swift build`, `swift test`, dash lint, and `openspec validate` pass.
