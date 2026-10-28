## 1. Reproduce

- [x] 1.1 `CaptureTests`: replay the 2026-10-27 alternation (`FS SBR`, `Kyla Wisniewski's screen, selected`, `FS SBR`, ...) through `SessionCoordinator`; expect one start, continuations only, and the topic as the title; watch it fail on current code
- [x] 1.2 `CaptureEngineTests`: the same alternation with captions through `CaptureEngine`; expect one transcript file, one save notification, one start notification, and `FS SBR` in the sidecar; watch it fail
- [x] 1.3 `AXReaderTests`: a fixture from the 17:48Z dump (the share-tab window listed first) where `readTitle` returns the tab label; assert it cleans to the fallback; watch it fail

## 2. Fix

- [x] 2.1 `TitleHygiene.clean`: a label ending in `'s screen` (straight or curly apostrophe), with or without a trailing `, selected`, returns the fallback
- [x] 2.2 `TitleHygieneTests`: selected, unselected, curly apostrophe, truncated name, and mixed case clean to the fallback; `Mohamed Omar's Zoom Meeting` and `Screen review` stay real
- [x] 2.3 A session started under the label adopts the topic without a split (coordinator test)
- [x] 2.4 Fault-inject: revert 2.1 and confirm 1.1, 1.2, 1.3, 2.2, and 2.3 fail

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `~/.steno/logs/summarization.jsonl` line count unchanged
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [x] 3.3 Commit by concern; validate strictly; update `STATUS.md`
- [ ] 3.4 Bundle and reinstall (done 2026-10-27, from a local merge with `fix-webex-caption-capture`; Accessibility re-granted); the next Zoom call with a screen share yields one transcript and one summary (not yet observed; merged before it at the user's request)
