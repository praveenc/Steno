# Status

Thin, volatile pointer to the current state. For behavior see `openspec/`; for release
history see `CHANGELOG.md`.

## Active change

None. Working tree clean. The engineering-quality hardening track is complete: all six
items are shipped and archived.

## Recently shipped: hardening track

A six-part hardening pass triggered by recurring regressions while adding features. Each
shipped as its own change (build + full suite green on the host, committed in the git-ops
container):

1. `chore: CI gate` (no spec): GitHub Actions runs `swift build` + `swift test` on every
   push and pull request, so regressions surface automatically instead of by hand.
2. `test-ax-readers`: a thin `AXNode` seam plus fixture-backed tests now cover the
   per-platform Accessibility caption readers (Zoom, WebEx, Slack), previously verified
   only against a live meeting. This is the primary guard against the capture regressions.
3. `fix-session-context-pairing`: the engine emits a finalized transcript and its meeting
   context as one `SavedTranscript` value, closing a SwiftUI observation-ordering hazard
   that could summarize a transcript with a different meeting's title on a platform switch.
4. `crash-safe-transcript-write`: transcript rewrites are atomic (temp file plus rename),
   so an interrupted write cannot corrupt a meeting's transcript. The dual grace timeouts
   were reviewed and deliberately left as-is (distinct cases, not a live bug).
5. `harden-summarization`: a shared `SubprocessRunner` bounds kiro-cli and
   credential_process with a timeout (a hung child no longer stalls the single-flight
   queue), the pending queue is deduped by transcript URL, and credential_process is
   tokenized shell-style.
6. `notes-duration-cache`: meeting duration is persisted in the sidecar at finalize and
   preferred on refresh, so the Notes list no longer re-reads every transcript body to
   recompute an unchanging value.

The suite grew from 295 to 331 tests over the track.

## Known follow-ups (not yet scheduled)

- `SummaryStore.index` still reads every note's frontmatter on each Notes refresh to match
  notes to transcripts. Caching that index is a larger change, deferred deliberately.
- The AX tree walk still runs synchronously on the main actor each poll; moving it off the
  main actor or capping node counts is a possible future performance change.
- The six capability specs still carry the placeholder `## Purpose  TBD` line from their
  archive scaffolding; a one-time cleanup could fill these in.

## History

Capture, summarization, notes browsing, onboarding, and settings are all shipped and
archived (see `openspec/changes/archive/` and `CHANGELOG.md`). The full suite is 295
tests. The one outstanding manual checkpoint from `capture-meetings` (a live-meeting end
to end check) is a runtime verification, not code work.
