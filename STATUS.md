# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

None. Working tree clean. A hardening track is in progress (see Next action); four of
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
4. `crash-safe-transcript-write`: SHIPPED and archived. Transcript rewrites are now atomic
   (temp file plus rename), so an interrupted write can no longer corrupt a whole
   meeting's transcript. The dual grace-timeout logic was reviewed and deliberately left
   as-is: it is not a live bug, the two timeouts serve distinct cases (process gone vs
   process alive but UI unreachable) and screen share is held by Zoom's connected-time
   signal, not by a timeout.
5. `harden-summarization`: NEXT. Add a subprocess timeout for kiro-cli and
   credential_process (a hung child currently stalls the single-flight queue forever),
   dedupe the pending summarization queue by URL, and tokenize credential_process
   commands shell-style.
6. `notes-browser-perf`: persist meeting duration in the sidecar at finalize and stop the
   full-disk re-read on every Notes refresh.

## History

Capture, summarization, notes browsing, onboarding, and settings are all shipped and
archived (see `openspec/changes/archive/` and `CHANGELOG.md`). The full suite is 295
tests. The one outstanding manual checkpoint from `capture-meetings` (a live-meeting end
to end check) is a runtime verification, not code work.
