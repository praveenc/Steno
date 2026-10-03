## Why

A 30-minute WebEx meeting on 2026-10-02 (one call; `Call duration` read 23:30 at 13:22:41, so it began at 12:59:11) was captured as four transcripts totalling 229 bytes, none containing speech.
Two defects combine, both visible in what Steno wrote to disk.

The splits come from the title.
WebEx 46.9 alternates the meeting between its main window, titled with the meeting subject, and a small window titled `Webex multitasking floating window`.
`WebexMeetingSource.readTitle` accepts any title other than the literal `Webex`, so the chrome title passes through as a real subject, and each swap is two different real titles: a title-switch split.

The empty transcripts come from the readers.
None of the three known caption layouts (panel group, hub cells, overlay) matched, and the only lines captured were meeting-info rows (`Access Code: 24820641177`) and chat (`brb`), picked up by the overlay reader.
Its info-row denylist entries carry a trailing colon (`"access code:"`) but are compared against the speaker with the colon already stripped (`"access code"`), so the denylist never matches.
Every WebEx transcript since WebEx was updated on 2026-09-11 has been one or two lines of chat or info text.
The user reports that captions show in a separate panel at the bottom of the main meeting window, turned on from Meetings & Calls > Meeting & Call Controls > Start or stop closed captions; the diagnostic dump from this meeting was taken while the floating window was active and has no caption tree in it, so the caption reader for 46.9 cannot be written from it.

## What Changes

- WebEx window chrome titles (`Webex multitasking floating window`, and the bare `Webex`) are generic labels: they never become a session title and never trigger a title switch.
- When WebEx exposes more than one in-meeting window, the reader prefers a window whose title is the meeting subject over a chrome window, for both the title and the caption search.
- A session that started under the generic fallback title adopts the first real title the meeting later exposes, so the transcript is named for the meeting even when capture began in the chrome window.
- The overlay reader's info-row denylist matches the speaker as it is actually compared, so `Access Code: ...` and the other listed info rows are never captured as captions.
- The WebEx diagnostic records every window of every WebEx process at full depth, marks which window the reader chose, and is written when a meeting window has no captions even if a stray non-caption line was read, so the next meeting with captions on produces the tree the 46.9 caption reader needs.
- Not in this change: the 46.9 caption reader itself. It needs the next dump and is the follow-up change.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Meeting identity and title treats WebEx window chrome titles as generic, requires the subject window to be preferred, and lets a fallback-titled session adopt a later real title; Live transcript capture states that meeting-information rows are not caption text.

## Impact

- `Sources/StenoCore/Capture/TitleHygiene.swift`: chrome titles join the generic set.
- `Sources/StenoCore/Capture/CaptureSession.swift`: a continued session with the fallback title adopts a real one.
- `Sources/StenoCore/Capture/CaptureEngine.swift`: the adopted title reaches the active session and the sidecar.
- `Sources/StenoCore/Capture/Sources/WebexMeetingSource.swift`: subject-window preference; denylist comparison fixed.
- `Sources/StenoCore/Capture/Sources/WebexCaptureDiagnostics.swift`: deeper, labelled dump.
- Tests in `AXReaderTests` (fixtures built from the 2026-10-02 dump), `CaptureTests` (the four-way split replayed through the coordinator), `CaptureEngineTests`, and the diagnostic render.
- No settings, file format, or other-platform change.
