# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

None. Working tree clean. A hardening track is in progress (see Next action); five of
its items are shipped and archived.

## Next action

Engineering-quality hardening, sequenced as separate changes so each ships and archives
on its own:

1. `chore: CI gate` (no spec): SHIPPED. GitHub Actions runs `swift build` + `swift test`
   on every push and pull request.
2. `test-ax-readers`: SHIPPED and archived. A thin `AXNode` seam plus fixture-backed
   tests now cover the per-platform Accessibility caption readers.
3. `fix-session-context-pairing`: SHIPPED and archived. The engine emits a finalized
   transcript and its meeting context as one `SavedTranscript` value, closing a SwiftUI
   observation-ordering hazard on a platform switch.
4. `crash-safe-transcript-write`: SHIPPED and archived. Transcript rewrites are atomic
   (temp file plus rename), so an interrupted write cannot corrupt a transcript. Dual
   grace timeouts reviewed and deliberately left as-is (not a live bug).
5. `harden-summarization`: SHIPPED and archived. A shared `SubprocessRunner` bounds
   kiro-cli and credential_process with a timeout (a hung child no longer stalls the
   single-flight queue), the pending queue is deduped by transcript URL, and
   credential_process is tokenized shell-style.
6. `notes-browser-perf`: NEXT. Persist meeting duration in the sidecar at finalize and
   stop the full-disk re-read on every Notes refresh (currently `refresh()` reads every
   note's frontmatter and every transcript's full text to recompute an unchanging
   duration, on every appear, status change, and save).

## History

Capture, summarization, notes browsing, onboarding, and settings are all shipped and
archived (see `openspec/changes/archive/` and `CHANGELOG.md`). The full suite is 295
tests. The one outstanding manual checkpoint from `capture-meetings` (a live-meeting end
to end check) is a runtime verification, not code work.
