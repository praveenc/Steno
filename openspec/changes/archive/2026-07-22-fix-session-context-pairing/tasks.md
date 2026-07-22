## 1. Reproduce

- [x] 1.1 Add a regression test that drives a platform switch through the engine and the app with the adverse observation order, asserting the old transcript is summarized with its own title (fails against current code)

## 2. Pair the transcript with its context in the engine

- [x] 2.1 Add a `SavedTranscript` value type (url plus `MeetingContext`)
- [x] 2.2 In `CaptureEngine.finalize()`, build the context from the finalized session and set a single observable `lastSaved: SavedTranscript?` atomically; keep `lastSavedURL`/`lastSavedSummary` as derived conveniences
- [x] 2.3 Update the reveal affordances in `CaptureStatusPill` to read `lastSaved?.url` (no behavior change)

## 3. Consume the pair in the app

- [x] 3.1 Change `AppModel.handleTranscriptSaved` to take `SavedTranscript` and pass its paired context to the summarizer; make `summarizeLastTranscript` use `lastSaved`
- [x] 3.2 Delete the `pendingContext` field and `noteActiveSession`
- [x] 3.3 Replace the two summarize-related `.onChange` closures in `RootView` with one `.onChange(of: engine.lastSaved)`

## 4. Verify and ship

- [x] 4.1 The regression test passes; `swift build` and `swift test` are green on the host
- [x] 4.2 Sensitive-file check, then commit inside the git-ops container with a conventional message
- [x] 4.3 Archive the change and update STATUS.md
