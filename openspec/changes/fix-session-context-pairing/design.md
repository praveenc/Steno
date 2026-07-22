## Context

`CaptureEngine` publishes observable state for the status indicator: `activeSession`,
`lastSavedURL`, `lastSavedSummary`, `capturedLineCount`, `phase`. The app-level summarize
trigger currently reconstructs "which meeting does this saved transcript belong to?" by
reading `activeSession` at one moment and `lastSavedURL` at another, through two separate
`.onChange` subscriptions in `RootView`. Those two mutations happen in a single
`tick()` on a switch, and SwiftUI batches and re-evaluates observation without ordering
guarantees between distinct `.onChange(of:)` closures, so the correlation is unsound.

The context the summarizer needs (title, platform, start date) is fully known at
`finalize()` time: it is exactly the session being finalized. There is no reason to
recover it from a second, later-observed property.

## Goals / Non-Goals

**Goals:**
- Make the finalized transcript and its meeting context one indivisible value, so the
  summarize trigger cannot pair a transcript with a different meeting's context.
- Keep the fix minimal and local to the capture/app boundary.
- Cover the switch case with a regression test that drives the adverse observation order.

**Non-Goals:**
- Not changing the session lifecycle, the grace timeouts, or the transcript write path
  (those are a separate hardening change).
- Not changing the sidecar, filenames, note rendering, or provider behavior.
- Not changing the manual-summarize or backfill paths, which already derive context from
  the transcript itself and are not subject to this hazard.

## Decisions

### Emit a paired "last saved" value from the engine
Introduce a small value type:

```
struct SavedTranscript: Equatable, Sendable {
    let url: URL
    let context: MeetingContext
}
```

`CaptureEngine.finalize()` builds the `MeetingContext` from the session it is finalizing
(title, platform display name, start date) and sets a single observable
`private(set) var lastSaved: SavedTranscript?` in the same statement it records the URL.
`lastSavedURL` and `lastSavedSummary` remain as derived conveniences for existing UI
(`lastSavedURL` becomes `lastSaved?.url`), so the reveal affordances do not change.

Because `url` and `context` are set together as one property, a single `.onChange(of:
engine.lastSaved)` observation delivers them as a pair. There is no second property to
race against.

### AppModel consumes the pair; the side channel is removed
`AppModel.handleTranscriptSaved(_:)` takes the `SavedTranscript` and calls
`summarizer.handleSessionEnd(transcriptURL: saved.url, context: saved.context)`.
`noteActiveSession` and the `pendingContext` field are deleted. `activeSession` is still
observed by the status indicator for the live recording face, unchanged.

`summarizeLastTranscript()` (the manual "Summarize" button for the last saved transcript)
uses `lastSaved` too, so it also gets the correct paired context instead of the stashed
one.

### RootView observation
`RootView` replaces its two summarize-related `.onChange` closures with a single
`.onChange(of: model.engine.lastSaved)` that forwards the pair. The `activeSession`
observation for the status face stays if still needed; the summarize-path one is gone.

### Context fidelity
`finalize()` already writes the sidecar from the same session facts. Building the
`MeetingContext` from those same facts keeps the note title, filename, and frontmatter
identical to today for the common (non-switch) case, and correct for the switch case.

## Risks / Trade-offs

- Behavior change surface: the manual `summarizeLastTranscript` now uses the session
  context captured at finalize rather than a live-session stash. This is strictly more
  correct (the live session may already be a different meeting) and matches what the
  automatic path does.
- `MeetingContext` is built eagerly at every finalize even when summarization is disabled.
  It is a tiny struct; the cost is negligible and it removes a class of bugs.
- Existing tests that assert on `lastSavedURL` keep working because it stays as a derived
  accessor.
