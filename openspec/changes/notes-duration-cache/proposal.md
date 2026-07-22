## Why

The Notes list recomputes each meeting's duration by reading the full transcript on every
refresh. `NotesBrowserModel.refresh` maps every transcript through
`MeetingContext.fromTranscript`, which reads the entire `.txt` to find the first and last
caption timestamps (`TranscriptTimestamp.span`) and derive the meeting length. `refresh`
runs on the Notes view appearing, after every summarization completes, after each manual
summarize, and whenever a transcript is saved. So the whole transcripts directory is read
end to end, repeatedly, to recompute a value that is fixed the moment a meeting ends.

For a user with many or long meetings this is O(total transcript bytes) per refresh, on
the main actor, for no benefit: a finalized transcript's duration never changes.

## What Changes

- Persist the meeting duration in the transcript sidecar (`.meta.json`) at finalize, when
  the engine already holds the timestamped caption lines and can compute the span once.
- `MeetingContext.fromTranscript` prefers the sidecar's stored duration and skips reading
  the transcript body entirely when it is present. The existing derivations (timestamp
  span, then filename-start-to-mtime) remain as fallbacks for legacy transcripts whose
  sidecar predates this field or is absent, so nothing regresses.
- The sidecar's `duration` is optional and decodes leniently, so older sidecars without it
  still load.
- No change to the note format, filenames, the list's appearance, or capture behavior.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `notes-browser`: deriving a meeting's context for the list SHALL use the duration
  persisted at capture time when available, rather than re-reading the transcript body on
  every refresh.

## Impact

- Code: `TranscriptSidecar` (add optional `duration`), `CaptureEngine.finalize` (compute
  and store it from the accumulator), `MeetingContext.fromTranscript` (prefer the sidecar
  duration, fall back to the current logic).
- Tests: the sidecar round-trips duration and decodes without it; `fromTranscript` uses
  the sidecar duration without reading the body and falls back correctly when it is
  absent; the engine writes a duration matching the caption span.
- Out of scope (documented follow-up): `SummaryStore.index` still reads every note's
  frontmatter on each refresh to match notes to transcripts. Caching that index is a
  larger change tracked separately; this change addresses the transcript-body reads only.
