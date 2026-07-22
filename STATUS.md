# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

None. The last shipped change (`timestamp captions for accurate duration`) is archived
and the working tree is clean. A hardening track is queued (see Next action).

## Next action

Engineering-quality hardening, sequenced as separate changes so each ships and archives
on its own:

1. `chore: CI gate` (no spec): GitHub Actions runs `swift build` + `swift test` on every
   push and pull request, so regressions are caught automatically rather than by hand.
2. `test-ax-readers`: introduce a thin `AXElement` seam and golden-tree fixtures so the
   Accessibility caption readers (the most regression-prone code) are unit tested rather
   than only manually verified.
3. `harden-capture-lifecycle`: remove the observable side channel that threads session
   context to the summarizer (a two-`onChange` ordering hazard on a platform switch),
   consolidate the dual grace timeouts into one explicit state machine, and make the
   transcript write crash-safe.
4. `harden-summarization`: add a subprocess timeout for kiro-cli and credential_process,
   dedupe the pending summarization queue by URL, and tokenize credential_process
   commands shell-style.
5. `notes-browser-perf`: persist meeting duration in the sidecar at finalize and stop the
   full-disk re-read on every Notes refresh.

## History

Capture, summarization, notes browsing, onboarding, and settings are all shipped and
archived (see `openspec/changes/archive/` and `CHANGELOG.md`). The full suite is 295
tests. The one outstanding manual checkpoint from `capture-meetings` (a live-meeting end
to end check) is a runtime verification, not code work.
