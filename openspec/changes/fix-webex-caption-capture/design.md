## Context

WebEx 46.9 (`Cisco-Systems.Spark`, running from the upgrades folder, not `/Applications`) shows captions in a separate small window.
The 2026-10-09 dump lists four windows: the caption window (role empty, title `Window`, children `AXButton desc="Close"` and `AXButton desc="More options for closed captions"`), an empty `AXUnknown` window, the subject-titled meeting window, and the hub.
No node in any window carries caption text.
The meeting window's chat panel exposes each message as an `AXCell` whose description is `<text>, <sender>, <h:mm AM|PM>, Press Enter key to navigate to the action buttons`, with an `AXScrollArea > AXTextArea` body, under an `AXScrollArea` described `thread conversation history, list`.
The overlay reader returns the first `Name: text` value it finds, and that is how the two chat lines got into the transcript.

NoteBuddy 6.18.8 recorded the same AX silence on WebEx 46.8, where the strip was inside the meeting window, and added `WebexCaptionOCR` as a fourth reader: screenshot, crop, Vision, `Name: text` grouping.
It confirmed live capture with it.
NoteBuddy never fixed its own chat-as-caption leak (it documents it as open), and it never tried `AXManualAccessibility` on WebEx.

## Goals / Non-Goals

**Goals:**
- Capture WebEx 46.9 speech on the next meeting, without waiting for another dump.
- Keep chat out of the transcript.
- Make the next dump answer two questions: is the caption text reachable through AX at all (attributes, hidden element arrays, Chromium opt-in), and, if OCR yields nothing, which stage failed.

**Non-Goals:**
- Auto-opening the captions panel. NoteBuddy's toggle incident (presses that turned the user's captions off) is the reason; Steno stays read-only apart from the one opt-in probe.
- An in-app Screen Recording banner. macOS prompts once; the dump records a denied grant. A banner can follow if the grant proves to be a recurring stumbling block.
- WebEx's own transcript export.

## Decisions

1. **OCR is the last reader, gated on the 46.9 caption window.**
   `readAllCaptions` tries the panel, hub cells, and overlay first, then calls OCR only when `findCaptionWindow` finds a window whose children are all buttons, at most four, one naming closed captions.
   Requiring button-only children keeps out the meeting window (it has a timer and much more) and the older floating overlay (its caption text is an AX element the overlay reader handles).
   The OCR reader is a defaulted parameter of `readAllCaptions`, so tests pass a recorder and can never reach the screen; a mutable global seam was tried first and rejected because parallel suites can race on it.

2. **Capture the caption window alone with ScreenCaptureKit, not `screencapture -l`.**
   NoteBuddy shells out to `screencapture` and writes a temp PNG.
   ScreenCaptureKit (`SCScreenshotManager.captureImage` with a `desktopIndependentWindow` filter) captures the same single window in-process with no temp file, and is the supported API on macOS 26.
   The window is matched by owning pid and AX frame within 4 points, never by title: WebEx titles it `Window`, and window titles of other apps are withheld until Screen Recording is granted.
   No crop: the caption window is the strip.

3. **The poll stays synchronous; capture runs in a detached task.**
   `CaptureEngine.tick` reads every source synchronously on the main actor each 1.5 s.
   The OCR read returns the newest finished result (discarded after 5 s) and starts a new capture only when none is in flight and 1.5 s have passed, with the state behind a `Mutex`.
   The first poll after the window appears returns nothing; the accumulator already treats captions as a rolling window, so one empty poll loses nothing.

4. **Dedup reuses `TranscriptAccumulator`.**
   OCR lines are plain `CapturedLine`s; the accumulator's exact-repeat window and progressive-growth collapse handle the strip's word-by-word growth, as they do for the AX overlay.
   Grouping follows NoteBuddy: a `Name: text` line opens a caption, a speakerless line continues it, a leading speakerless line is dropped, and speaker names may contain digits, dots, hyphens, parentheses, `@`, `&`, `_`, and the curly apostrophe (`Peter M. O’Donnell (AWS)`).

5. **Chat is excluded structurally, inside the overlay reader.**
   `findOverlayCaptionText` does not descend into an `AXTextArea`, an `AXScrollArea` whose description contains `conversation history`, or an `AXCell` whose description ends with the action-button hint.
   WebEx's float caption element is role empty or `AXStaticText`, never a text area, so none of the three can drop a real caption.
   The dump does not print text-area values, so whether the leaked line came from the cell's static text or the body is not known; all three exits are closed and each is tested on its own.

6. **One Accessibility write, in the diagnostic only.**
   WebEx's 20-deep `AXUnknown` chains are the shape of embedded Chromium that has not been asked for its full tree.
   Once per WebEx process per launch, when the caption window has no text-bearing descendant, the diagnostic sets `AXManualAccessibility` on the app element and records the AX error and the caption window's child count, then reports on the next dump whether the count grew.
   `AXEnhancedUserInterface` is not set: it changes window animation for the user.
   The write is injected as a closure so tests record calls instead of making them.

7. **The dump reports the OCR outcome.**
   Permission, window matching, capture, and recognition cannot run in tests.
   The OCR reader records its last outcome (no pid or frame, permission not granted, no window matched with the candidate frames, capture failed, or the image size, recognized line count, caption count, and the first lines) and the dump prints it whenever the caption window exists.

## Risks / Trade-offs

- [The ad-hoc signature changes on every build, so the Screen Recording grant may drop like the Accessibility one] -> Same mitigation as Accessibility: re-grant after install, or sign with a stable certificate (README).
- [OCR misreads a word or a name] -> Visible and correctable in the note; losing the meeting is worse. The 0.45 confidence floor drops toolbar glyphs.
- [The AX frame and the ScreenCaptureKit frame disagree on a scaled or multi-display setup] -> The dump lists the pid's window frames beside the AX frame, so the first meeting shows any mismatch.
- [`AXManualAccessibility` changes WebEx behavior or performance] -> Set once, only on the WebEx process, only when the caption window has no text; Chromium treats it like VoiceOver being on. If the dump shows the text appears, a later change can read it and the OCR becomes a fallback.
- [The caption window shape changes in the next WebEx build] -> The OCR is gated on it, so capture would stop again; the dump's attribute section and window list make the new shape visible.
- [`SCShareableContent` is fetched on every capture] -> At most once per 1.5 s and only during a WebEx meeting with no AX captions; not measured.

## Migration Plan

Install the new bundle; macOS prompts for Screen Recording the first time a WebEx caption window appears; grant it, then quit and reopen Steno if macOS asks.
Rollback is reinstalling the previous bundle; no data format changes.
