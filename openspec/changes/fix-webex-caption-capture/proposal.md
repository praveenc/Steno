## Why

WebEx speech has not been captured since WebEx updated on 2026-09-11.
On the 2026-10-09, 10-16, and 10-23 calls captions were on and visible, yet Steno captured only chat lines or nothing; on 10-23 NoteBuddy, running alongside, captured 863 captions from the same call.
Both diagnostic dumps show why: WebEx 46.9 puts its closed captions in a separate small window (title `Window`, empty role) whose only Accessibility children are a Close button and a closed-captions options button.
The caption text has no Accessibility element, so no AX reader can see it.
NoteBuddy (MIT) found the same on WebEx 46.8 and confirmed an OCR fallback live; it is a reference here, not a template.

The two 2026-10-09 lines came from the chat panel: the overlay reader matches any `Name: text` value and walked into the chat history.

## What Changes

- A last-resort WebEx caption reader captures the meeting window with ScreenCaptureKit, crops its bottom caption strip, and recognizes its `Name: text` lines with Vision.
  It runs only when the panel and hub-cell readers find nothing and WebEx 46.9's button-only caption-controls window is present, so a WebEx build that exposes captions through AX never captures the screen.
  With that window present the overlay reader is skipped: on 46.9 its only matches were info rows, chat, and a chat notification.
- It needs the macOS Screen Recording permission, requested at most once per launch; without it the reader returns nothing, which is today's behavior.
- The overlay reader never reads WebEx chat: it does not descend into a text area, the conversation-history list, or a chat message cell.
- Not in this change: a deeper attribute diagnostic and an `AXManualAccessibility` probe (kept on `stash/webex-caption-capture`), and auto-opening the captions panel.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Live transcript capture excludes chat panels and allows a screen-text fallback for WebEx captions with no Accessibility element; the extraction contract adds the 46.9 caption window and the fallback's place in the reader order.

## Impact

- New `Sources/StenoCore/Capture/Sources/WebexCaptionOCR.swift` (ScreenCaptureKit, Vision, Synchronization; system frameworks only).
- `Sources/StenoCore/Capture/Sources/WebexMeetingSource.swift`: `findCaptionWindow`, chat exclusion in the overlay reader, OCR as the last reader.
- `Sources/StenoCore/Capture/AX/AXReading.swift`: `frame` and `pid` on the `AXNode` seam.
- New permission: Screen Recording. Like Accessibility, it keys on the code signature, so an ad-hoc rebuild may require re-granting.
