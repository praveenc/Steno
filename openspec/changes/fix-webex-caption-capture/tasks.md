## 1. Caption window

- [x] 1.1 `frame` and `pid` on the `AXNode` seam (live `AXPosition`/`AXSize`, `AXUIElementGetPid`; fakes nil)
- [x] 1.2 `WebexMeetingSource.findCaptionWindow`: button-only children (at most four), one naming closed captions
- [x] 1.3 Test with the 2026-10-09 window list (caption window found; meeting window, empty `AXUnknown` window, and older float with text are not); fault-inject the button-only rule

## 2. OCR reader

- [x] 2.1 `WebexCaptionOCR.captions(fromLines:)` and `splitSpeaker`, adapted from NoteBuddy (MIT), allowing the curly apostrophe
- [x] 2.2 Live read: Screen Recording preflight, one request per launch; ScreenCaptureKit capture by pid and frame; Vision at 0.45; detached task, `Mutex` cache, 1.5 s spacing, 5 s staleness
- [x] 2.3 `readAllCaptions(_:ocr:)`: OCR last, only with the caption window
- [x] 2.4 Tests: grouping, leading tail, speaker shapes; panel and overlay each win without asking OCR; caption window alone returns OCR lines; no caption window never asks; three growing polls yield one line; fault-inject each

## 3. Chat exclusion

- [x] 3.1 `findOverlayCaptionText` stops at an `AXTextArea`, a conversation-history scroll area, and an action-hint message cell
- [x] 3.2 Tests with the 2026-10-09 chat subtree (both real lines; body as bare text and as `Sender: text`); a float caption beside chat is still read; each guard tested alone and fault-injected

## 4. Verify and ship

- [x] 4.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times (443 tests); `summarization.jsonl` and the WebEx dump unchanged by the suite
- [x] 4.2 No U+2014 or U+2013 in any touched file
- [x] 4.3 Bundle and install (CDHash `37024104`); user re-granted Accessibility
- [ ] 4.4 Live WebEx call with captions on: Screen Recording granted, speech in the transcript, no chat lines
- [ ] 4.5 Validate strictly; merge fast-forward to `main`; archive on `main`; commit the archive
