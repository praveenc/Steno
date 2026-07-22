## Context

`TranscriptSidecar` is a small JSON file written beside each transcript at finalize,
recording `title`, `platform`, and `startedAt`. It is best-effort: a missing or unreadable
sidecar falls back to file-name-derived context. `MeetingContext.fromTranscript` already
reads the sidecar for the title; for duration it instead reads the whole transcript to
compute the caption-timestamp span, or falls back to filename-start-to-mtime.

At finalize the engine holds the `TranscriptAccumulator`, whose `lines` carry per-line
`timestamp`s. The first and last timestamps are exactly the span `fromTranscript` later
recovers by re-parsing the file. Computing it once at finalize and storing it removes the
repeated full-text reads.

## Goals / Non-Goals

**Goals:**
- Stop reading transcript bodies on every Notes refresh to compute an unchanging duration.
- Compute the duration once, at finalize, from data already in memory.
- Preserve exact behavior for legacy transcripts (no sidecar, or a sidecar without the new
  field): the current timestamp-span and mtime fallbacks still apply.

**Non-Goals:**
- Not caching the note index (`SummaryStore.index`); that is a separate, larger change.
- Not changing the sidecar's role as best-effort, or making capture depend on it.
- Not changing how duration is displayed.

## Decisions

### Add an optional `duration` to the sidecar
`TranscriptSidecar` gains `var duration: TimeInterval?`. Being optional, an older sidecar
that lacks it decodes to `nil` (JSON decoding of a missing optional key is `nil`), so no
migration is needed. The encoder omits it when `nil` via the default Codable behavior for
optionals is to encode `null`; to keep old and new files clean we rely on lenient decode
rather than presence, so a `null` or absent value both mean "not stored".

### Compute the duration at finalize
`CaptureEngine.finalize` computes the span from the accumulator's timestamped lines: the
last line's timestamp minus the first, when both exist and the last is after the first.
It writes this into the sidecar it already constructs. The accumulator exposes `lines`
(each a `CapturedLine` with an optional `timestamp`); finalize reads the first and last
non-nil timestamps. When there are fewer than two timestamps (a one-line meeting, or an
untimestamped path), duration is `nil` and the reader falls back as today.

### `fromTranscript` prefers the stored duration
`MeetingContext.fromTranscript` reads the sidecar first (it already does, for the title).
If the sidecar carries a `duration`, use it and do not read the transcript body for
duration. Only when the sidecar has no duration does it fall back to the existing
timestamp-span read, then to the filename-start-to-mtime estimate. The title logic is
unchanged.

This means the common path (a transcript captured after this change) reads only the small
JSON sidecar, not the full `.txt`, during a Notes refresh.

## Risks / Trade-offs

- A sidecar-stored duration is fixed at finalize. If a user hand-edits a transcript later
  to add or trim caption lines, the stored duration will not reflect the edit, whereas the
  old body-read would. This is acceptable: the sidecar is Steno's own capture record, edits
  to the transcript body are out of scope, and re-deriving on every refresh purely to catch
  manual edits is exactly the cost this change removes. Legacy transcripts (no stored
  duration) still re-derive from the body, so nothing that lacks a cached value regresses.
- The engine now computes a span at finalize. This is O(lines) over in-memory data, once
  per meeting, negligible compared to the per-refresh full-file reads it removes.
- Sidecar remains best-effort: if the sidecar write fails, `fromTranscript` still derives
  the duration from the body as before. No new failure mode.
