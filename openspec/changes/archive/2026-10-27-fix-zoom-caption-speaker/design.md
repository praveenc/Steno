## Context

- Zoom 7.2.2 (88465) was installed at `/Applications/zoom.us.app` on 2026-09-23 23:18 (the `Info.plist` modification time).
- Share of Zoom caption lines in `~/.steno/transcripts` with a `Speaker: ` prefix: 100 percent on every day from 2026-09-01 through 2026-09-23, then 0 to 2 lines per day from 2026-09-25 on.
- A live read of `AXTable desc="Closed caption subtitles"` in `us.zoom.xos` on 2026-10-27 at 20:27Z (7 rows): every cell (`AXCell`, identifier `CellView`) has exactly two children, both `AXStaticText`, no `AXImage`.
  The first value is the speaker, including a conference room (`SJC1-08.401`) and a name with an apostrophe (`Peter M. O'Donnell`); the second is the caption.
- `readCaptions` assigns `speaker` from an `AXImage` description and `text` from every `AXStaticText` in turn, so the last static text wins and no speaker is set.

## Goals / Non-Goals

**Goals:**

- Zoom 7.2.2 captions carry their speaker again.
- The pre-7.2.2 layout (speaker image plus caption text) reads exactly as before.

**Non-Goals:**

- Recovering speakers for past transcripts.
- Changing how a cell with one static text reads (caption text, no speaker).

## Decisions

### Speaker is the first static text only when the cell has no image and more than one static text

Within one cell: if an `AXImage` is present, its description is the speaker (old layout).
Otherwise, with two or more static texts, the first is the speaker and the last is the caption.
With one static text, it is the caption and the speaker is empty.
The last static text stays the caption in every case, which is what the reader returns today, so captions are unchanged and only the speaker is added.

Alternative: parse a `Speaker: text` prefix out of the caption.
Rejected: the live caption values carry no prefix; the speaker is a separate element.

Alternative: take the speaker from the first static text even when an image is present.
Rejected: no dump shows the old layout with two static texts, so changing its rule would be a guess.

## Risks / Trade-offs

- [A future layout puts something other than the speaker first, such as a timestamp] → The first static text would land in the speaker field and appear as `HH:MM: text`; the transcript keeps the caption, and the next diagnostic shows the shape. The 7.2.2 dump has no such element.
- [A caption cell split into two text runs] → The first run would read as the speaker. Not observed: all seven live cells had exactly two static texts with the name first.

## Notes moved from STATUS.md (2026-12-04)

Confirmed live after install: every Zoom caption line in `~/.steno/transcripts` from 2026-11-02 to 2026-11-20 has a speaker (40 transcripts, 9,201 lines, rechecked 2026-12-04), which settles task 3.4.
