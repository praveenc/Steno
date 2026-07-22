# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

None. Working tree clean. A hardening track is in progress (see Next action); three of
its items are shipped and archived.

## Next action

Engineering-quality hardening, sequenced as separate changes so each ships and archives
on its own:

1. `chore: CI gate` (no spec): SHIPPED. GitHub Actions runs `swift build` + `swift test`
   on every push and pull request.
2. `test-ax-readers`: SHIPPED and archived. A thin `AXNode` seam plus fixture-backed
   tests now cover the per-platform Accessibility caption readers (previously only
   manually verified).
3. `fix-session-context-pairing`: SHIPPED and archived. The engine now emits a finalized
   transcript and its meeting context as one `SavedTranscript` value, closing a SwiftUI
   observation-ordering hazard that could summarize a transcript with a different
   meeting's title on a platform switch. Regression test included.
4. `harden-capture-lifecycle`: NEXT. Consolidate the dual grace timeouts
   (`graceWindow` / `processRunningGrace`) into one explicit state machine with pinned
   transitions, and make the transcript write crash-safe (the current seek-0 / write /
   truncate rewrite can corrupt the file on a mid-write crash).
5. `harden-summarization`: add a subprocess timeout for kiro-cli and credential_process,
   dedupe the pending summarization queue by URL, and tokenize credential_process
   commands shell-style.
6. `notes-browser-perf`: persist meeting duration in the sidecar at finalize and stop the
   full-disk re-read on every Notes refresh.

## History

Capture, summarization, notes browsing, onboarding, and settings are all shipped and
archived (see `openspec/changes/archive/` and `CHANGELOG.md`). The full suite is 295
tests. The one outstanding manual checkpoint from `capture-meetings` (a live-meeting end
to end check) is a runtime verification, not code work.
