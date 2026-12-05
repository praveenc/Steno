# Status

Thin, volatile pointer to the current state.
For behavior see `openspec/specs/`; for history see `openspec/changes/archive/` and `git log`.

## Active change

None. `main` at `f9c9320` is installed in `/Applications` (byte-identical build, 2026-12-05); 543 tests pass; no open OpenSpec changes; no branches but `main`.
The 2026-12-04 audit's "Sure" items are all fixed; its "Needs review" items are the next phase (the list is in the 2026-12-05 session, not yet in the repo).

Waiting on live checks:

- The first Zoom meeting on this build is the first in-meeting run of `fix-capture-poll-cost` (merged before one, at the owner's request).
  Expect a normal `Zoom_*` transcript with speakers; run `Scripts/measure-poll.sh 30` during it, expecting a few percent of the main thread.
  If captions go missing, the capture roots' menu-bar skip is the first suspect (`axAppRoot(bundleId:includeMenuBars:)`).
- The first Slack huddle on this build is the first live run of the caption-revision merge (`TranscriptAccumulator.revises`); captions must be on.
- Not seen live yet: the capture popover's "Summarizing with ..." line (snapshot only) and the still watching dot (tests only).
- The Zoom one-root-per-poll fix and the diagnostics-only-when-silent fix pay off during a meeting; idle Zoom and Slack measured 2.4 to 2.6 percent on 2026-12-05, same as before. Measure during the next Zoom and WebEx calls.

Deferred by the owner: capturing a meeting with captions off (audio transcription with SpeechAnalyzer; no speaker names, needs Microphone permission), as its own change.

## Open follow-ups

- The next WebEx call is the first live run of the screen-text caption reader (`fix-webex-caption-capture`); no WebEx transcript since 2026-11-20.
  The checks and the `Last caption OCR:` diagnostic are in its archived `tasks.md` (6.7).
- Zoom "Time remaining" reset rule (audit item B8): blocked on live timer readings; proposal and design in `docs/zoom-time-remaining/`.
- Moving the Accessibility walk off the main thread waits on an in-meeting `Scripts/measure-poll.sh` reading (sizing in the archived `fix-capture-poll-cost` design).
- The Notes index is not cached, by decision (2026-11-22): 243 notes take 73 ms, off the main actor.

## Recently shipped

Each entry is archived under `openspec/changes/archive/<date>-<name>/`.

- 2026-12-04 `sync-menu-bar-states`: the app-shell menu bar requirement names the No captions state.
- 2026-12-04 `settings-feedback-and-summarizer-line`: a "Saved" mark in Settings, the summarizer named in Settings and the capture popover, and the watching dot's halo kept inside the capsule.
- 2026-12-04 `sync-settings-file-on-load`: a settings value changed on load is written back at launch.
- 2026-12-04 `fix-capture-poll-cost`: the idle capture poll costs 2.2 percent of the main thread (28 ms per poll), from 10.8 percent.
- 2026-12-04 `fix-no-summary-filter-exit`: Meetings and No summary are one choice of list, so leaving the No summary filter works.
- 2026-12-04 `warn-when-captions-off`: a No captions status and one notification after 15 seconds without captions; the wait defaults to 15 seconds.
- 2026-12-03 `fix-slack-huddle-detection`: Slack 4.53 huddles are found by Leave Huddle, titled from the bottom bar, and read from the panel or overlay; caption revisions merge.
- 2026-11-23 `label-live-recording-row`: the meeting being recorded shows as Recording and is never summarized.
- 2026-11-23 stable signing (commit `c1e9714`, no OpenSpec change): `Scripts/bundle.sh` signs with "Steno Local Signing", so rebuilds keep Accessibility and Screen Recording (README, "Signing and Accessibility").
- 2026-11-22 `fix-webex-caption-capture`: WebEx 46.9 and 46.10 captions are read from the meeting window by OCR.
- 2026-11-22 `run-kiro-cli-directly`: Steno runs the kiro-cli executable behind the toolbox shim, so summaries call no tools.
- 2026-11-22 `pass-kiro-prompt-on-stdin`: the kiro-cli prompt goes on stdin, so a prompt over 1 MiB no longer fails with `E2BIG`.
- 2026-11-22 `add-prompt-duration`: the summarization request header carries `Duration:`.
- 2026-11-22 `remove-provider-display-name`: the unused host-derived provider name is removed.
- 2026-11-21 `ui-redesign`: every surface redesigned; plan and screenshots in `docs/ui-redesign/`.
