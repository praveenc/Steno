## 1. Persist duration in the sidecar

- [x] 1.1 Add an optional `duration: TimeInterval?` to `TranscriptSidecar`, decoding leniently so older sidecars without it load as nil
- [x] 1.2 In `CaptureEngine.finalize`, compute the span from the accumulator's first and last timestamped lines and store it in the sidecar it writes

## 2. Prefer the persisted duration

- [x] 2.1 In `MeetingContext.fromTranscript`, use the sidecar's duration when present and skip the transcript-body read; keep the timestamp-span and mtime fallbacks for when it is absent

## 3. Tests

- [x] 3.1 The sidecar round-trips a duration and decodes to nil when the field is absent
- [x] 3.2 `fromTranscript` uses the sidecar duration without reading the body (assert via a sidecar duration that differs from what the body would yield), and falls back correctly when the sidecar has no duration
- [x] 3.3 The engine writes a sidecar whose duration matches the caption span for a captured session
- [x] 3.4 Existing duration-label and notes-row tests still pass

## 4. Verify and ship

- [x] 4.1 `swift build` and `swift test` green on the host
- [x] 4.2 Sensitive-file check, then commit inside the git-ops container with a conventional message
- [x] 4.3 Archive the change and update STATUS.md
