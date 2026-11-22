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

## Revision before landing (2026-11-22)

The 10-23 revision was never run on a live call: the next install (2026-10-28) was the UI redesign without this branch, and the 11-13 and 11-20 WebEx calls ran `main`'s reader, which captured a code block from chat (18 lines) and a chat notification (1 line).
The branch was cherry-picked onto `main` (no conflicts except `STATUS.md`) and tested against the data that exists.

7. **One name per speaker, by first sighting.**
   NoteBuddy's OCR of the 10-23 strip, saved as `WebEx_unknown_2026-10-23_13-01-10.txt`, spells six people 34 ways after the truncation mark is dropped: spacing before the parenthesis ("Ben Schiborr(He" and "Ben Schiborr (He"), Cyrillic look-alikes ("Нe", "Не", "Hе"), and a first letter cut off at the strip edge ("en Schiborr(He", "ohamed Omar (A").
   `TranscriptAccumulator` collapses growth only within one speaker, so each spelling breaks a caption into a new line.
   `WebexCaptionOCR` keeps a map, for the life of the process, from a speaker key (Cyrillic look-alikes folded to Latin, spaces and punctuation removed, lowercased) to the first spelling seen, and a key that is a one- or two-character head-trimmed suffix of a known key maps to it as well.
   The map is not reset per meeting because the OCR reader does not see session boundaries; across meetings it only maps a person to an earlier spelling of the same name.
   Alternative: fuzzy matching by edit distance; it lost because two real people with similar names would merge, and every observed variant is covered by the three rules above.
8. **The chat guard matches both hint spellings.**
   WebEx 46.10 (2026-11-20 dump) ends chat cells with "Press Enter to navigate to the action buttons"; 46.9 used "Press Enter key to navigate"; the guard matches "to navigate to the action buttons".
9. **Settings shows the Screen Recording grant.**
   Like Accessibility, the grant keys on the code signature, so each ad-hoc rebuild drops it (seen today for Accessibility) and the reader then returns nothing with no visible cause until after the meeting.
   A row in Settings > General reads `CGPreflightScreenCaptureAccess()` and opens the Screen Recording pane; it never requests the permission itself, so opening Settings causes no prompt.
