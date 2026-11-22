## Context

**Revised after the 2026-10-23 live call.** The first version screenshotted the button-only window and read nothing for the whole call (about 900 captures, no captions), while NoteBuddy 6.18.24 read 863 captions from the same call by OCR of the meeting window's bottom strip (its log: `source=ocr`, rows 2 to 4 per read). The button-only window is the captions' hover controls; the caption text is painted into the meeting window. Steno's only two lines were a chat notification read by the overlay reader (the chat panel itself was closed, so the chat guards did not apply).

WebEx 46.9 (`Cisco-Systems.Spark`, running from the upgrades folder, not `/Applications`) shows captions in a separate small window.
The 2026-10-09 and 2026-10-16 dumps both list it: role empty, title `Window`, children `AXButton desc="Close"` and `AXButton desc="More options for closed captions"`, and no node anywhere carrying caption text.
Chat messages in the meeting window are `AXCell`s described `<text>, <sender>, <h:mm AM|PM>, Press Enter key to navigate to the action buttons`, with an `AXScrollArea > AXTextArea` body, under an `AXScrollArea` described `thread conversation history, list`.

## Goals / Non-Goals

**Goals:** capture WebEx 46.9 speech; keep chat out of the transcript.

**Non-Goals:** auto-opening the captions panel (NoteBuddy's toggle presses turned users' captions off); any write to another app's Accessibility tree; a Screen Recording banner (macOS prompts once).

## Decisions

1. **The caption-controls window gates OCR; the meeting window is what OCR reads.**
   `readAllCaptions` tries panel and hub cells; then, if `findCaptionWindow` finds the button-only window (at most four children, all buttons, one naming closed captions), it OCRs the meeting window, else it reads the overlay.
   `findMeetingWindow` excludes the controls window, which also carries a closed-captions button.
   The OCR reader is a defaulted parameter of `readAllCaptions`, so tests pass a recorder and never reach the screen.
2. **ScreenCaptureKit captures the meeting window; Steno crops the bottom 20 percent.**
   Matched by owning pid and AX frame within 4 points, never by title (titles are withheld before Screen Recording is granted); no subprocess and no temp file. 0.20 is NoteBuddy's measured strip (captions at 7 to 15 percent, toolbar near 21 percent), which read the 2026-10-23 call in full.
2b. **With the controls window present, the overlay reader is skipped.**
   On 46.9 every AX `Name: text` value seen was an info row, chat, or a chat notification, never a caption, and the notification is outside the chat panel the chat guards cover.
3. **The poll stays synchronous; capture runs in a detached task.**
   Each 1.5 s poll returns the newest finished result (dropped after 5 s) and starts a capture only when none is in flight; state is behind a `Mutex`. The first poll returns nothing, which the rolling-window accumulator absorbs.
4. **Dedup is `TranscriptAccumulator`'s.**
   OCR lines are plain `CapturedLine`s: a `Name: text` line opens a caption, a speakerless line continues it, a leading speakerless line is dropped; speaker names allow digits, dots, hyphens, parentheses, `@`, `&`, `_`, the curly apostrophe, and the ellipsis.
   WebEx truncates long names and OCR reads the mark as `...`, `..`, or U+2026 (all in NoteBuddy's transcript of the call), so a trailing truncation is dropped from the name; otherwise one growing caption repeats under each spelling.
6. **The WebEx diagnostic prints the last OCR outcome** (no pid or frame, permission not granted, no window matched with the candidate frames, capture failed, or image and strip size with recognized lines), because the 2026-10-23 failure left no record of which stage failed.
5. **Chat is excluded structurally in the overlay reader.**
   It does not descend into an `AXTextArea`, a conversation-history `AXScrollArea`, or an action-hint `AXCell`. The float caption element is role empty or `AXStaticText`, never a text area, so none can drop a real caption.

## Risks / Trade-offs

- [The Screen Recording grant drops on an ad-hoc rebuild] -> Re-grant after install, or sign with a stable certificate (README).
- [OCR misreads a word or name] -> Visible and correctable in the note; losing the meeting is worse. A 0.45 confidence floor drops toolbar glyphs.
- [AX and ScreenCaptureKit frames disagree on a scaled or multi-display setup] -> Capture returns nothing; the live call shows it. The stashed diagnostic records candidate frames if needed.
- [A WebEx update changes the caption window's shape] -> The gate stops matching and capture stops; the existing diagnostic dump shows the new shape.
- [Captions popped out or moved away from the bottom of the meeting window] -> The strip reads nothing; the dump's OCR line shows the strip's recognized lines.
- [A short speaker name ending in dots is shortened] -> Only a trailing run of dots, ellipsis, and an opening parenthesis is dropped; real names do not end that way.
