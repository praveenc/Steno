## Context

`WebexMeetingSource` reads captions from a live WebEx meeting through the Accessibility tree, in three layouts (structured Captions panel, unified-hub `AXCell` rows, floating overlay), preferring them in that order. It is registered second in the production `CompositeMeetingSource` (Zoom, WebEx, Slack) and has fixture-backed reader tests.

A review found three issues, verified against the code:

1. `WebexMeetingSource.readTitle` falls back to the literal `"Webex Meeting"` when no meaningful window title exists (`WebexMeetingSource.swift:212-216`). `TitleHygiene.junk` lists `"zoom meeting"` but not `"webex meeting"` (`TitleHygiene.swift:11-18`), so the WebEx fallback passes the filter and `TitleHygiene.isReal` returns true for it. Confirmed by reproducing the exact `clean`/`isReal` logic: `"Zoom Meeting"` becomes the safe default, `"Webex Meeting"` passes through.

2. WebEx has no diagnostics file. `ZoomCaptureDiagnostics` and `SlackCaptureDiagnostics` each dump their AX tree to `~/.steno/logs/` when a meeting is active but no captions are read, throttled by the log file's own mtime. WebEx, the least field-verified reader, has nothing.

3. The `Capture session lifecycle` requirement states screen-share continuity and connected-time-reset splitting as platform-neutral, but both are Zoom-only. `isCaptureProcessRunning()` is overridden only in Zoom (`ZoomMeetingSource.swift:57-59`); the default is `false` (`MeetingSource.swift:98-101`). Only Zoom populates `connectedElapsed`; WebEx and Slack always pass `nil`.

The through-line: WebEx's only session-split signal is the title (it emits `meetingId: ""` and no `connectedElapsed`), so a wrong-but-persisted fallback title is both a display bug and a capture-correctness bug, because it can stand in as the split signal.

## Goals / Non-Goals

**Goals:**

- The WebEx platform-only fallback title is treated as generic, matching the existing Zoom behavior.
- WebEx has the same throttled, local-only, capture-safe diagnostics Zoom and Slack have, so a live miss can be pinned to the real AX tree.
- The spec says what is true: the Zoom-only continuity and timer-reset behaviors are scoped to platforms that expose those signals.
- Build stays warning-free; the existing 383 tests keep passing, plus new coverage for the two code changes.

**Non-Goals:**

- The repository-wide stable-identifier inconsistency. WebEx and Slack always emit empty identifiers, Zoom often does, and the identity requirement still says "stable." Reconciling it touches all three platforms and the identity requirement, so it is a separate change.
- Any live-meeting verification. This change adds the diagnostics that make verification possible; it does not verify the bundle IDs, the three layouts, or which layout a given WebEx version exposes.
- Changing WebEx's title derivation itself, or giving WebEx a stable id or an elapsed timer. Those are larger and need a live meeting to design against real AX data.

## Decisions

### Fix the title in `TitleHygiene`, not in the WebEx reader

The generic-label rule already lives in one place, `TitleHygiene.junk`, and `"zoom meeting"` is already there. Adding `"webex meeting"` puts the WebEx fallback on exactly the same footing with a one-line change, and keeps the "what counts as generic" decision in the single spot that owns it.

Alternative considered: stop `WebexMeetingSource.readTitle` from returning `"Webex Meeting"` at all (return `""` and let the fallback happen downstream). Rejected: it splits the generic-label decision across two files, and the reader's explicit fallback string is reasonable on its own; the bug is only that the filter did not know about it.

The match is case-insensitive already (`junk.contains(trimmed.lowercased())`), so `"Webex Meeting"`, `"WebEx Meeting"`, and `"webex meeting"` all fold to the one entry.

### `WebexCaptureDiagnostics` mirrors the existing two, not a shared abstraction

`ZoomCaptureDiagnostics` and `SlackCaptureDiagnostics` are near-identical already: same throttle-by-mtime, same depth/node caps, same `appendTree` walk, differing mainly in the "reason" header and which roots they dump. The lazy move is a third file in that shape, not a refactor that extracts a shared base for three call sites mid-change.

Extracting a shared `CaptureDiagnostics` helper is a reasonable follow-up once there are three copies to compare, but doing it here would touch Zoom and Slack for no behavior gain and widen the diff past the actual goal. So: one new file modeled on `ZoomCaptureDiagnostics`, dumping the WebEx roots (the first matching bundle-id root, and any others found), with a WebEx-specific reason line.

### The diagnostics dump fires on the same condition Zoom uses

Zoom dumps when a meeting is active but `readCaptions` returned empty (`ZoomMeetingSource.swift:36-42`). WebEx's equivalent: a meeting window was found (`findMeeting` returned non-nil) but `readAllCaptions` returned empty. That is the exact "we are in a meeting but see no captions" case the dump exists to explain, and for WebEx it is also the most likely real failure, since the reader is unverified against a live meeting.

It stays best-effort and throttled, and it never changes the returned observation, so it cannot affect capture.

### Scope the lifecycle spec by capability, not by naming Zoom

The reworded requirement says "for a platform that exposes an elapsed-since-join timer" and "for a platform that reports whether its capture process is still running," rather than naming Zoom. That keeps the spec describing capabilities a reader can have, so if WebEx or Slack later gain a timer or a process-running check, the requirement already covers them without another edit. A new scenario states the title-only case (WebEx, Slack today) plainly: two same-titled back-to-back meetings are not split, because the title is the only signal available.

## Risks / Trade-offs

**The title fix changes what gets persisted for a real WebEx meeting that genuinely has no better title** -> Before, such a meeting was titled "Webex Meeting"; now it becomes "Untitled meeting". That is the intended correction (the label was never a real subject), and the summarizer can still generate a title from the transcript, so no information is lost. Consistent with how Zoom already behaves.

**The diagnostics dump walks the WebEx AX tree when captions are empty** -> Bounded exactly as Zoom's is: throttled to once per 60s by the log file mtime, capped by depth and node count. A meeting that is active with no captions for a long time writes the file at most once a minute. No new risk beyond what Zoom and Slack already accept.

**Reworded lifecycle requirement could read as removing a guarantee** -> It does not remove behavior; it scopes two guarantees to the platforms that can honor them and adds a scenario making the title-only limitation explicit. The Zoom scenarios still pass unchanged. This is honesty about existing behavior, not a behavior change.

## Migration Plan

None. No data format, file location, settings, or provider change. Rollback is a revert. Verification runs on the host: `swift build` for warnings, `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` for the suite. The diagnostics file itself can only be confirmed against a live WebEx meeting with captions failing to read, which is out of scope; the render test covers the formatting deterministically.

## Open Questions

- Do the four target bundle identifiers and the three caption layouts still match current WebEx? Not answered here by design; the diagnostics this change adds are what will answer it from a real meeting.

## Notes moved from STATUS.md (2026-12-04)

Field-tested for several days on a live WebEx: capture works once closed captions are on in the meeting.
