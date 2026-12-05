## Why

The WebEx screen-text (OCR) caption fallback kept one process-wide speaker-name map and last result.
A spelling seen in one meeting renamed the next meeting's speakers, and a result up to 5 seconds old reached the next meeting.
Its capture gate also equalled the 1.5 second poll period, so a poll that ran slightly early skipped its read, halving the read rate.

## What Changes

- The OCR's speaker spellings and last result reset when a capture session begins, and a read started before the session began is dropped.
- The capture gate allows a read 0.25 seconds early, so jittered polls each read while reads still never overlap.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Live transcript capture (per-meeting screen-text state and per-poll reads).

## Impact

- `CaptureEngine`, `MeetingSource`, `CompositeMeetingSource`, `WebexMeetingSource`, `WebexCaptionOCR`.
- New tests in `Tests/StenoTests/WebexOCRStatePropertyTests.swift`.
