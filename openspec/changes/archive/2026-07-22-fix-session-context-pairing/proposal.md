## Why

On a platform or meeting switch, a saved transcript can be summarized with the wrong
meeting's context (title, date, platform), producing a note whose title and filename
belong to a different meeting.

The cause is a SwiftUI observation-ordering hazard. `RootView` wires two independent
`.onChange` handlers to the capture engine: one observes `activeSession` and stashes a
`pendingContext` in `AppModel`; the other observes `lastSavedURL` and summarizes using
that stashed context. On a switch, `CaptureEngine.tick` runs `finalize()` (which sets
`lastSavedURL` to the OLD transcript) and then `beginSession()` (which sets
`activeSession` to the NEW meeting) within one tick. SwiftUI does not guarantee the two
`.onChange` handlers fire in the order the properties were mutated, so when the
`activeSession` handler runs first, `pendingContext` is overwritten with the NEW meeting
before the OLD transcript is handed to the summarizer. The OLD transcript is then
summarized as the NEW meeting.

A regression test drives the adverse handler order end to end and confirms the OLD
transcript's note is titled with the NEW meeting's name.

## What Changes

- Pair each finalized transcript with the context of the session that produced it, as
  one atomic value emitted by the capture engine, instead of correlating two separately
  observed properties after the fact.
- The engine exposes the finalized transcript together with its own session's title,
  platform, and start, so the app hands the summarizer a transcript and a context that
  cannot desync.
- Remove the `activeSession`-driven `pendingContext` side channel from the summarize
  path. `activeSession` remains for the live status indicator only.
- No user-facing feature change; this is a correctness fix. The transcript sidecar,
  filenames, and note format are unchanged.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `transcript-summarization`: the automatic-on-session-end trigger SHALL summarize a
  finalized transcript with the context of the session that produced it, even when
  another session begins in the same capture cycle.

## Impact

- Code: `Sources/StenoCore/Capture/CaptureEngine.swift` (emit the finalized transcript
  and its context together), `Sources/StenoCore/AppModel.swift` (consume the paired
  value; drop the `pendingContext` side channel), `Sources/StenoCore/RootView.swift`
  (observe the paired signal).
- Tests: a new regression test for the switch-context pairing.
- No change to persisted files, settings, or the summarization providers.
