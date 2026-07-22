## Why

The macOS Accessibility (AX) caption readers are the most regression-prone code in
Steno, yet they have no automated coverage. `Tests/StenoTests/MeetingSourceTests.swift`
exercises only the pure string helpers (`classify`, `parseHubCell`, `looksLikeCaptionValue`,
`parseOverlay`). The tree walks that actually read a live meeting, `readCaptions`,
`findCaptionRoot`, `hasMeetingWindow`, `readTitle`, `readMeetingId` for Zoom;
`readAllCaptions`, `findMeetingWindow`, `findCaptionsGroup`, `readHubCellCaptions` for
WebEx; `readCaptions`, `findCaptionContainer`, `findHuddleWindow` for Slack, run only
against real `AXUIElement` trees and are verified by hand against a running meeting.

The recent git history is a run of point fixes to exactly this untested logic:
`prevent transcript split on screen share`, `finalize Zoom session promptly`, `capture
Slack captions across windows`, `capture Slack captions in unlabeled group`. Each fixed
one platform quirk with nothing guarding the others, which is the direct cause of the
regressions seen while adding features.

## What Changes

- Introduce a thin `AXNode` seam: a protocol that exposes the handful of reads the
  readers already use (role, description, title, value text, children, and, for the
  app-root entry points, windows). The production type is a struct wrapping a real
  `AXUIElement`; tests use an in-memory tree.
- Refactor the free functions in `AXReading.swift` and the three meeting sources to read
  through `AXNode` instead of `AXUIElement` directly. This is behavior-preserving: the
  same attributes are read in the same order to the same depth.
- Add golden-tree fixtures that model the real AX layouts each reader targets (Zoom
  caption table, WebEx captions panel / hub cells / floating overlay, Slack labeled
  container / combined-caption fallback / cross-window panel), and unit tests that pin
  each reader's output against them, including the screen-share and post-call states
  that earlier fixes addressed.
- No user-facing behavior changes and no new dependencies.

## Capabilities

### New Capabilities
<!-- none -->

### Modified Capabilities
- `meeting-capture`: promote the previously implicit AX caption-extraction and
  meeting-detection behavior to a specified, testable contract, so each platform's
  reader has a pinned expected output for its known UI layouts.

## Impact

- Code: `Sources/StenoCore/Capture/AX/AXReading.swift`, the three
  `Sources/StenoCore/Capture/Sources/*MeetingSource.swift` readers, and
  `SlackCaptureDiagnostics.swift` (reads through the same seam).
- Tests: new fixture-backed suites under `Tests/StenoTests/`.
- No change to persisted files, settings, the capture engine's session logic, or the
  summarization path.
