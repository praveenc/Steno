## Why

A review of the WebEx capture path found three issues, from a real bug to spec statements that promise behavior WebEx does not have.

The `WebexMeetingSource` returns the literal `"Webex Meeting"` as a fallback title, but `TitleHygiene.junk` filters `"zoom meeting"` and not `"webex meeting"`, so that generic label passes the filter and is persisted as a real meeting title.
This matters doubly for WebEx: the session coordinator splits back-to-back meetings on three signals, and WebEx supplies neither a stable identifier nor a connected-time timer, so a title change is its only split signal.
A generic-but-persisted title is both wrong on the note and the single thing WebEx relies on to separate two meetings.

WebEx is also the only one of the three sources with no capture diagnostics.
Zoom and Slack each dump their Accessibility tree to a log file when a meeting is active but no captions are read, so a recurring miss can be pinned to the real AX structure.
WebEx capture is transcribed from a prior tool and unverified against a live meeting, which is exactly the case where a diagnostic dump is most valuable, and it has none.

Finally, the meeting-capture spec states the screen-share continuity and connected-time-reset behaviors as if platform-neutral, but both exist only in Zoom.
WebEx and Slack inherit `isCaptureProcessRunning() == false` and expose no elapsed timer, so those scenarios cannot pass for them.
The spec should say what is true.

## What Changes

- Add `"webex meeting"` to `TitleHygiene.junk` so the WebEx fallback title is treated as generic and replaced with the safe default, exactly as `"zoom meeting"` already is.
- Add `WebexCaptureDiagnostics`, mirroring `ZoomCaptureDiagnostics` and `SlackCaptureDiagnostics`: a throttled, best-effort, local-only dump of the WebEx Accessibility tree when a meeting is active but the caption reader returns nothing. It never affects capture.
- Wire the diagnostics dump into `WebexMeetingSource.currentObservation()` on the empty-captions path, the way Zoom already does.
- Correct the `Capture session lifecycle` requirement so the screen-share continuity and connected-time-reset split are scoped to platforms that expose those signals (today, Zoom), rather than stated as universal.

## Capabilities

### New Capabilities

None. No new behavior; this hardens an existing capability.

### Modified Capabilities

- `meeting-capture`: the `Capture session lifecycle` requirement is reworded so the screen-share-continuity and connected-time-reset guarantees are scoped to platforms that expose those signals, and a scenario is added making explicit that WebEx's generic fallback title is treated as generic. The title-hygiene and diagnostics code changes need no other spec change: the generic-label behavior is already required by the `Meeting identity and title` requirement (the WebEx fallback slipping through is a violation of it, not a new rule), and per-platform diagnostics are an unspecified implementation detail, as the existing Zoom and Slack dumps already are.

## Impact

Affected code:

- `Sources/StenoCore/Capture/TitleHygiene.swift`: one entry added to the junk set.
- `Sources/StenoCore/Capture/Sources/WebexCaptureDiagnostics.swift`: new file, modeled on the Zoom and Slack diagnostics.
- `Sources/StenoCore/Capture/Sources/WebexMeetingSource.swift`: one call to the new diagnostics on the empty-captions path.
- `Tests/StenoTests/`: a title-hygiene case for the WebEx fallback, and a diagnostics render test.

No change to data formats, file locations, settings, providers, or the summarization pipeline.

Deliberately out of scope, unchanged:

- The repository-wide stable-identifier question. WebEx and Slack always emit empty identifiers and Zoom often does; the `Meeting identity and title` requirement still says "stable." Reconciling that touches all three platforms and the identity requirement itself, so it is left for a separate change rather than folded in here.
- Everything that needs a live WebEx meeting to settle: whether the four target bundle identifiers and the three caption layouts still match current WebEx, and which layout a given version exposes. This change adds the diagnostics that make that verifiable; it does not claim to have verified it.
