## 1. Fix the WebEx fallback title

- [x] 1.1 Add `"webex meeting"` to `TitleHygiene.junk` so the WebEx platform-only fallback folds to the safe default, as `"zoom meeting"` already does.
- [x] 1.2 Add a `TitleHygiene` test asserting `"Webex Meeting"`, `"WebEx Meeting"`, and `"webex meeting"` all clean to the fallback and are not `isReal`, alongside the existing Zoom case.
- [x] 1.3 Build and run the suite.

## 2. Add WebEx capture diagnostics

- [x] 2.1 Add `Sources/StenoCore/Capture/Sources/WebexCaptureDiagnostics.swift`, modeled on `ZoomCaptureDiagnostics`: `logURL` at `~/.steno/logs/webex-capture-diagnostic.txt`, `dumpIfStale(roots:)` throttled by the log file mtime, the same depth and node caps, and a WebEx-specific reason line.
- [x] 2.2 Wire it into `WebexMeetingSource.currentObservation()` on the empty-captions path: when `findMeeting` returned a window but `readAllCaptions` is empty, gather the matching WebEx roots and call `dumpIfStale`. It must not change the returned observation.
- [x] 2.3 Add a diagnostics render test asserting the dump names the WebEx roots and includes caption-bearing nodes, mirroring the Zoom and Slack diagnostics tests.
- [x] 2.4 Build and run the suite.

## 3. Correct the lifecycle spec (already authored as the delta)

- [x] 3.1 Confirm the `meeting-capture` delta scopes screen-share continuity and the connected-time reset to platforms that expose those signals, and adds the title-only and platform-only-label scenarios. (Authored; verify against the merged code before archive.)
- [x] 3.2 `openspec validate harden-webex-capture --strict`.

## 4. Verify

- [x] 4.1 `swift build` warning-free and the full suite passing on the host.
- [x] 4.2 Confirm the WebEx diagnostics dump is throttled and best-effort like the Zoom and Slack ones, and never alters the observation (by inspection and the render test).
- [ ] 4.3 Update `STATUS.md`, commit inside the container, and archive the change (syncing the delta into the main spec).

## 5. Out of scope, recorded

- [ ] 5.1 The repository-wide stable-identifier inconsistency (WebEx and Slack always empty, Zoom often empty, spec says "stable") is left for a separate change; note it in that change's proposal rather than here.
- [ ] 5.2 Live-meeting verification of the four bundle identifiers and the three caption layouts is what the new diagnostics enable; it is not performed by this change.
