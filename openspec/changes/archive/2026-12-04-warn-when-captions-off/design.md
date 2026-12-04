## Context

- Slack's log (`webapp-console*.log`): `Opened window: huddle_D08HC9G4G6Q` at 11:57:44 and its cleanup at 11:59:49 on 2026-12-03, and no `huddles-captions-turned-on` or `rooms.startTranscription` that day; the 07:29, 10:19, and 23:17 huddles on 12-02 each logged both.
- `~/.steno/logs/slack-capture-diagnostic.txt`, written 11:58:51: the huddle window with the gallery, the Huddles actions toolbar, and `Leave Huddle`, and no Transcript list, overlay, or caption text.
- The engine removes an empty transcript at finalize, so the session left no file and no Notes row.
- The Settings stepper ran 30 to 180 in 15 second steps; `~/.steno/capture-settings.json` stores 30.

## Goals / Non-Goals

**Goals:**

- A meeting Steno cannot capture says so while it is live.
- The wait after a meeting goes down to 15 seconds.

**Non-Goals:**

- Pressing the meeting app's captions control: Steno only reads meeting apps.
- Audio transcription.

## Decisions

### Warn after 15 seconds without a caption, once per meeting

`CaptureEngine.checkCaptions` runs on each continued poll; with no line yet and the session 15 seconds old it sets `captionsMissing` and notifies once.
A caption clears the flag; a new session resets the flag and the one-warning latch; finalize clears the flag.
Alternative: warn at session start.
Rejected: captions take a few seconds to appear after someone speaks, so every meeting would warn.
Alternative: notify on every poll or with no limit.
Rejected: noise; the status carries the ongoing state.

### The status is a capture state, not a banner

`CapturePillState.noCaptions(title:platform:)` (orange, `captions.bubble`) takes the recording state's place in the capsule and menu bar, with help text naming the platform.
Alternative: keep the recording state and add a line to the detail popover.
Rejected: the capsule is what the user sees during a call.

### Grace window in steps from 15, with a one-time move of the old floor

`minGraceSeconds` 15, default 15, and `clampGrace` rounds to the nearest 15 second step before clamping, so a value always lands on the stepper's steps.
The settings file gains `version: 2`; a file without a version that stores exactly 30 loads as 15, and the next save writes the version, so a 30 chosen on this build stays 30.
Alternative: always map 30 to 15.
Rejected: a user who chooses 30 after this change would lose it on every launch.
The session coordinator's default is 15 too, so an engine built without settings matches.

## Risks / Trade-offs

- [A quiet start: nobody speaks for 15 seconds] → The status shows `No captions` until the first caption, and one notification is posted; it clears itself.
- [A 15 second wait ends a meeting on a brief dropout] → A process that is still running holds the session for 90 seconds on Zoom regardless; for Slack and WebEx a 15 second gap now splits a call into two transcripts. The user can raise it.
