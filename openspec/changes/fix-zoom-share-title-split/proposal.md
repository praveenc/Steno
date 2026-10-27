## Why

A Zoom screen share splits one meeting into many transcripts, many summaries, and many notifications.
On 2026-10-27 one two-hour `FS SBR` call became 24 transcripts and 24 notes, each with its own "recording started" and "transcript saved" notification.
Every one of the 23 splits was a title switch between `FS SBR` and `Kyla Wisniewski's screen, selected` while the call ran on.
The same pattern split three meetings on 2026-10-26 into ten extra transcripts (`Rodolfo Rodriguez...'s screen, selected`, `Saba Nasserzadeh's screen, selected`, `Patrick Stark's screen, selected`).

`ZoomMeetingSource.readTitle` takes the first `AXUnknown` child of the `Zoom Meeting` window whose description is not on a short skip list.
While someone shares, Zoom adds an `AXUnknown` tab for the share view, labelled `<name>'s screen, selected`, which the skip list does not cover.
Depending on which `Zoom Meeting` window and child order Zoom presents on a given poll, the reader returns that tab label or the topic, and the coordinator treats each change between two non-generic titles as a new meeting.
Silence during a document read is not the cause: no split on these days came from the grace timeout, one `FS SBR` session held through a 20-minute caption-free stretch (09:42 to 10:02) until the next title flip split it, and a 76-minute document read on 2026-10-26 stayed one transcript.

## What Changes

- A Zoom share-view tab label (`<name>'s screen`, optionally followed by `, selected`, with a straight or curly apostrophe and Zoom's truncated names such as `Rodolfo Rodriguez...`) is treated as generic: it never becomes a meeting title and never triggers a title switch.
- A session that started under that label therefore starts under the safe default and adopts the topic when Zoom shows it, through the existing fallback adoption rule.
- No change to the connected-time, meeting-id, platform, or grace-window boundaries.
- Not in this change: repairing the transcripts and notes already split on 2026-10-26 and 2026-10-27; that is a one-off data operation done separately with backups.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Meeting identity and title treats a meeting application's screen-share view label as generic, so a screen share neither titles a meeting nor splits it.

## Impact

- `Sources/StenoCore/Capture/TitleHygiene.swift`: the share-view label shape joins the generic set.
- Tests: `CaptureTests` (hygiene and a coordinator replay of the 2026-10-27 alternation), `CaptureEngineTests` (one transcript, one save notification, topic in the sidecar), `AXReaderTests` (a fixture from the 2026-10-27 diagnostic dump).
- No settings, file format, or other-platform change.
