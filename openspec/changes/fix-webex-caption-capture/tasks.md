## 1. Caption window

- [x] 1.1 Add `frame` and `pid` to the `AXNode` seam (live: `AXPosition`/`AXSize`, `AXUIElementGetPid`; fakes: nil by default)
- [x] 1.2 `WebexMeetingSource.findCaptionWindow`: a window whose children are all buttons (at most four) and one names closed captions
- [x] 1.3 Test with the 2026-10-09 window list: the caption window is found; the meeting window, the empty `AXUnknown` window, and an older float with caption text are not; fault-inject the button-only rule

## 2. OCR reader

- [x] 2.1 `WebexCaptionOCR.captions(fromLines:)` and `splitSpeaker`, adapted from NoteBuddy (MIT), allowing the curly apostrophe
- [x] 2.2 Live read: Screen Recording preflight, one request per launch; ScreenCaptureKit capture of the window matched by pid and frame; Vision at 0.45; detached task with a `Mutex` cache, 1.5 s spacing, 5 s staleness
- [x] 2.3 `readAllCaptions(_:ocr:)`: OCR last, only when the caption window exists; the OCR reader is a defaulted parameter
- [x] 2.4 Tests: grouping, leading tail, speaker shapes, reader order (panel wins and OCR not asked; caption window alone returns OCR lines; no caption window never asks), three growing polls through `TranscriptAccumulator` yield one line; fault-inject grouping, order, and dedup

## 3. Chat exclusion

- [x] 3.1 `findOverlayCaptionText` stops at an `AXTextArea`, a conversation-history scroll area, and an action-hint message cell
- [x] 3.2 Tests with the 2026-10-09 chat subtree (both real lines, body as bare text and as `Sender: text`): nothing captured, no structured captions; a float caption beside the chat is still read; each guard tested alone and fault-injected

## 4. Diagnostic

- [x] 4.1 `AXNode` attribute names, compact attribute rendering, and element-array reads; fakes take `attrs` and `arrays`
- [x] 4.2 Attribute section for windows with an empty or `AXUnknown` role or a closed-captions button: frame, every attribute to depth 6 (300 nodes), and element arrays other than `AXChildren` to depth 4
- [x] 4.3 One `AXManualAccessibility` write per WebEx process per launch when the caption window has no text, injected as a closure; result code and child count recorded, growth reported on the next dump
- [x] 4.4 Last OCR outcome recorded by the reader and printed when the caption window exists
- [x] 4.5 Tests: hidden element-array text appears; an ordinary meeting window gets no section; the probe fires once per pid and prints its code; a window with text is not probed; the OCR section appears only with the caption window; fault-inject each

## 5. Verify and ship

- [x] 5.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times (445 tests); `summarization.jsonl` line count and the live WebEx dump unchanged across test runs
- [x] 5.2 No U+2014 or U+2013 in any touched file
- [x] 5.3 Update `STATUS.md`
- [ ] 5.4 Validate strictly; merge fast-forward to `main`; archive on `main`; commit the archive
- [ ] 5.5 Bundle, reinstall, launch; user re-grants Accessibility, grants Screen Recording, and attends a WebEx with captions on; read the new dump's attribute, probe, and OCR sections and the transcript
