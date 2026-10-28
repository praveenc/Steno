## 1. Reproduce

- [x] 1.1 `AXReaderTests`: a Zoom 7.2.2 caption table fixture (cells of two `AXStaticText`, speaker first, from the 2026-10-27 live read) expects speaker and text per row; watch it fail on current code

## 2. Fix

- [x] 2.1 `ZoomMeetingSource.readCaptions`: with no `AXImage` and two or more static texts, the first is the speaker; the last is always the caption
- [x] 2.2 Tests: the old image layout reads unchanged; a single static text reads as caption with no speaker; a conference-room speaker and an apostrophe name read through
- [x] 2.3 Fault-inject 2.1 (revert; swap first and last; speaker from a lone text; text over image) and confirm each is caught; the last needed the image-wins test

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `~/.steno/logs/summarization.jsonl` line count unchanged
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [x] 3.3 Commit by concern; validate strictly; update `STATUS.md`
- [ ] 3.4 Install with the other pending changes (done 2026-10-27); the next Zoom transcript carries `Speaker: text` lines (not yet observed; merged before it at the user's request)
