## 1. Per-meeting OCR state

- [x] 1.1 Property tests: names from meeting A never appear in meeting B; a stale result is dropped; the engine resets the source per session and drops lines read before it
- [x] 1.2 Confirm they fail on the unfixed code
- [x] 1.3 Add `resetMeetingState(startedAt:)` and per-meeting `WebexCaptionOCR.Reads`
- [x] 1.4 Fault-inject each guard and confirm a test fails

## 2. Jitter-tolerant gate

- [x] 2.1 Property test: polls jittered 0.2 seconds around 1.5 seconds each start a capture, never overlapping
- [x] 2.2 Confirm it fails on the unfixed code
- [x] 2.3 Allow a capture 0.25 seconds early
- [x] 2.4 Fault-inject a zero tolerance and confirm the test fails

## 3. Spec

- [x] 3.1 MODIFIED delta of "Live transcript capture"
- [x] 3.2 `openspec validate fix-webex-ocr-state --strict`
