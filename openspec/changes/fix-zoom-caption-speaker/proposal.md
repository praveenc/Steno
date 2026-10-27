## Why

Zoom transcripts have carried no speaker names since Zoom 7.2.2 was installed on 2026-09-23 at 23:18.
The last transcript before it (2026-09-23 09:31) reads `Keith Rice: trying to yes`; the first after it (2026-09-25 08:39) reads `So World, I'm tight, ...`.
From 2026-09-25 to the morning of 2026-10-27, 7 of 18,588 Zoom caption lines carry a `Speaker: ` prefix, and those few read like caption text that happens to contain a colon; before, every line did.
Summaries cannot attribute decisions or action items, and the notes say so (the 2026-10-27 `FS SBR` note opens with "names are spelled as they appear or as best the context allows").

`ZoomMeetingSource.readCaptions` takes the speaker from an `AXImage` description in each caption cell.
A live read of the caption table during the 2026-10-27 13:08 meeting shows 7.2.2 cells hold two `AXStaticText` children and no `AXImage`: the first value is the speaker (`Bharath Sridharan`, `Peter M. O'Donnell`, `SJC1-08.401`), the second the caption.
The reader keeps the last static text, so the caption survives and the speaker is dropped.

## What Changes

- In a Zoom caption cell with no `AXImage`, the first `AXStaticText` is the speaker and the last is the caption text.
- A cell with an `AXImage` keeps reading the speaker from the image, so the pre-7.2.2 layout still works.
- A cell with a single static text is read as caption text with no speaker, as today.
- Not in this change: restoring speakers in transcripts already captured; the names were never written.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: the Zoom caption scenario of Deterministic caption extraction contract covers the 7.2.2 cell layout (speaker in the first static text) alongside the older speaker-image layout.

## Impact

- `Sources/StenoCore/Capture/Sources/ZoomMeetingSource.swift`: `readCaptions` cell parsing.
- `Tests/StenoTests/AXReaderTests.swift`: a fixture of the 7.2.2 cell, the old layout kept, and the single-text cell.
- No settings, file format, or other-platform change.
