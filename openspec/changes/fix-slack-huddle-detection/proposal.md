## Why

Steno missed a Slack huddle on 2026-12-01 (11:06 to 11:44, captions on): no session started, no transcript, and no diagnostic.
The last Slack transcript is from 2026-08-24, and the Slack diagnostic was last written on 2026-11-22.
A live read of Slack 4.53.292 during a test huddle on 2026-12-02 (07:29 to 07:30, captions on) shows why.
The huddle window is titled after its channel (`guardrails-bedrock-content-swat - Amazon - Slack`), and the main window keeps its view title (`Slackbot (DM) - Amazon - Slack`).
Slack's bundled code sets the old `Huddle: <channel> - <team> - Slack` title only for its older huddle window; the new multi-view window never sets it.
`SlackMeetingSource.classify` keys on that title, so all three window titles seen during the huddle read as unrelated, and Steno reported no meeting.

The captions themselves are still Accessibility text: a `Transcript` list whose items hold a name group and a text group.
While a line grows, Slack splits its text into runs (`...this is the`, ` `, `only`); Steno joins them as `the   only`.
The extra spaces break the accumulator's progressive-build collapse, so 858 of the 2,306 lines in the four saved Slack transcripts are stale partial copies of a later line.
The flat parser also tests every run as a possible speaker name, so a title-cased run such as `Way I` (spoken in the test huddle) can start a false speaker line.

The Slack reader also writes `~/.steno/logs/slack-capture-diagnostic.txt` itself whenever it reads no captions, so the unit tests of an empty huddle overwrite the user's real diagnostic.
The 2026-11-22 file (`Huddle with Team`, `Some unrelated chrome`) is a test fixture, and so is the 2026-12-02 09:57 file; neither came from Slack.

A huddle on 2026-12-02 at 23:15 on the second install was captured with its title and speaker, but kept two lines per utterance: Slack's recognizer revises earlier words as a caption grows (`Woman hits yes, there we go, we hit` became `Woman hit 3 yes, there we go. We hit 3. Did we start at 3?`), and the accumulator only merges a strict prefix.
The saved transcripts hold 12,435 such same-speaker revision pairs across Zoom, WebEx, and Slack, so this affects every platform.
The 10:31 empty session also left an `Untitled meeting` row in the Notes list after its empty file was removed.

## What Changes

- A Slack window holding a `Leave Huddle` button (the huddle toolbar's, the bottom bar's, or the channel header's `Leave huddle`) is an active huddle, whatever its title.
  The old `Huddle:` and `Huddle with` titles still win; the ambiguous-title fallback stays last.
- The huddle title is read from the main window's bottom bar (`Huddle in ` or `Huddle with ` followed by the name) as `Huddle: <name>`, never from a window title that changes as the user browses Slack.
- Captions are read per list item (name group, text group), and a text group's runs are joined with single spaces.
  The flat speaker-guessing parser stays as the fallback for layouts without items, and collapses spaces too.
- The combined `Speaker: text` fallback runs only in a window whose title names a huddle, so a huddle docked in the main window never reads chat as captions.
- A later read that revises a speaker's growing caption replaces the earlier read instead of adding a line, on every platform (see design for the rule).
  Replayed over the saved transcripts, Zoom goes from 54,202 to 41,615 lines, WebEx from 1,229 to 844, and Slack from 2,313 to 1,154.
- When a session that captured no lines removes its empty file, the Notes list rescans so its row goes too.
- The Slack diagnostic is written by the live poll, never by the pure reader, and dumps 25 levels deep (the transcript list sits 15 levels down).
- The caption overlay Slack shows over the huddle while the Captions panel is closed is read too: each caption is the name, a lone `:`, and the text runs.
  On the first install (2026-12-02 10:31) a live huddle was detected and titled, but its captions were only in this overlay, so the transcript stayed empty.
- Not in this change: audio transcription, and the capture poll's main-thread cost (a separate fix branch).

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Live transcript capture merges a recognizer's revisions of a growing caption into one line.
- `notes-browser`: Recording meeting in the list drops the row of a session that ended with no lines.
- `meeting-capture`: the Deterministic caption extraction contract covers Slack 4.53 huddle detection by the Leave Huddle button, the bottom-bar title, per-item caption reading with joined text runs, and the combined fallback's limit to huddle-titled windows.

## Impact

- `Sources/StenoCore/Capture/Sources/SlackMeetingSource.swift`: `findHuddleWindow`, `readTitle`, `readCaptions`, and new pure helpers.
- `Sources/StenoCore/Capture/TranscriptAccumulator.swift`: `revises`, used by the progressive-build and re-read rules.
- `Sources/StenoCore/Capture/CaptureEngine.swift`, `Sources/StenoCore/AppModel.swift`: `onTranscriptDiscarded`, which rescans the Notes list.
- New `Tests/StenoTests/TranscriptRevisionPropertyTests.swift`; a Notes list test in `CaptureSettingsTests.swift`.
- New `Tests/StenoTests/SlackHuddlePropertyTests.swift`: seeded property tests over generated Slack 4.53 trees, plus a fixture of the live read.
- No settings, file format, or permission change. The revision rule changes what Zoom and WebEx transcripts keep too.
