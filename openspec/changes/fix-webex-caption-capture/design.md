## Context

WebEx 46.9 (`Cisco-Systems.Spark`, running from the upgrades folder, not `/Applications`) shows captions in a separate small window.
The 2026-10-09 and 2026-10-16 dumps both list it: role empty, title `Window`, children `AXButton desc="Close"` and `AXButton desc="More options for closed captions"`, and no node anywhere carrying caption text.
Chat messages in the meeting window are `AXCell`s described `<text>, <sender>, <h:mm AM|PM>, Press Enter key to navigate to the action buttons`, with an `AXScrollArea > AXTextArea` body, under an `AXScrollArea` described `thread conversation history, list`.

## Goals / Non-Goals

**Goals:** capture WebEx 46.9 speech; keep chat out of the transcript.

**Non-Goals:** auto-opening the captions panel (NoteBuddy's toggle presses turned users' captions off); any write to another app's Accessibility tree; a Screen Recording banner (macOS prompts once).

## Decisions

1. **OCR is the last reader, gated on the caption window.**
   `readAllCaptions` tries panel, hub cells, overlay, then OCR only when `findCaptionWindow` finds a window whose children are all buttons (at most four), one naming closed captions.
   Button-only keeps out the meeting window and the older floating overlay, whose caption text is an AX element.
   The OCR reader is a defaulted parameter of `readAllCaptions`, so tests pass a recorder and never reach the screen.
2. **ScreenCaptureKit captures that one window.**
   Matched by owning pid and AX frame within 4 points, never by title (WebEx titles it `Window`); no crop, since the window is the strip; no subprocess and no temp file.
3. **The poll stays synchronous; capture runs in a detached task.**
   Each 1.5 s poll returns the newest finished result (dropped after 5 s) and starts a capture only when none is in flight; state is behind a `Mutex`. The first poll returns nothing, which the rolling-window accumulator absorbs.
4. **Dedup is `TranscriptAccumulator`'s.**
   OCR lines are plain `CapturedLine`s: a `Name: text` line opens a caption, a speakerless line continues it, a leading speakerless line is dropped; speaker names allow digits, dots, hyphens, parentheses, `@`, `&`, `_`, and the curly apostrophe.
5. **Chat is excluded structurally in the overlay reader.**
   It does not descend into an `AXTextArea`, a conversation-history `AXScrollArea`, or an action-hint `AXCell`. The float caption element is role empty or `AXStaticText`, never a text area, so none can drop a real caption.

## Risks / Trade-offs

- [The Screen Recording grant drops on an ad-hoc rebuild] -> Re-grant after install, or sign with a stable certificate (README).
- [OCR misreads a word or name] -> Visible and correctable in the note; losing the meeting is worse. A 0.45 confidence floor drops toolbar glyphs.
- [AX and ScreenCaptureKit frames disagree on a scaled or multi-display setup] -> Capture returns nothing; the live call shows it. The stashed diagnostic records candidate frames if needed.
- [A WebEx update changes the caption window's shape] -> The gate stops matching and capture stops; the existing diagnostic dump shows the new shape.
