## Context

`WebexCaptionOCR` is a static reader: each synchronous poll returns the newest finished OCR result and may start one detached capture.
Its state lived in one static `Mutex` for the whole process, and nothing told it when a meeting began.

## Decisions

- `MeetingSource` gains `resetMeetingState(startedAt:)`, a no-op by default; `CaptureEngine.beginSession` calls it, `CompositeMeetingSource` fans it out, and `WebexMeetingSource` resets the OCR.
  The engine already owns session boundaries, so the source does not have to infer them.
- The clock-free bookkeeping moves into `WebexCaptionOCR.Reads`, so tests drive it with a fake clock and fake results.
- A capture is tagged with its start time.
  A capture that started before the current meeting only frees the gate; its lines and spellings are discarded.
  Kept lines are stamped with the capture's start, and the engine drops a line stamped before its session began, which covers the poll that starts the session before the source is reset.
- The reset keeps the gate (`inFlight`, `lastStart`), so captures never overlap across a meeting boundary.
- The gate allows a capture at `minPollInterval - 0.25` seconds.
  The in-flight check is what prevents overlapping OCR; the time check only bounds the rate, now at one read per 1.25 seconds.
  Gating on in-flight alone would let a slow-poll burst start reads back to back.

## Risks

- The live capture path (ScreenCaptureKit, Vision) is not exercised in tests; only the bookkeeping is.
