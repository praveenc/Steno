## Why

WebEx speech has not been captured since WebEx updated on 2026-09-11.
On the 2026-10-09 call, captions were on and visible, yet the transcript held only two chat lines.
The diagnostic dump from that call shows why: WebEx 46.9 puts its closed captions in a separate small window (title `Window`, empty role) whose only Accessibility children are a Close button and a closed-captions options button.
The caption text has no Accessibility element, so no AX reader can see it.
NoteBuddy (MIT) found the same thing on WebEx 46.8 (2026-09-02) and fixed it with a last-resort OCR reader, which it confirmed live (373 captions on its first call).

The two lines that were captured came from the chat panel.
The overlay reader matches any `Name: text` value and walked into the chat history.

## What Changes

- A new last-resort WebEx caption reader captures the 46.9 caption window's pixels with ScreenCaptureKit and recognizes its `Name: text` lines with Vision.
  It runs only when the panel, hub-cell, and overlay readers all find nothing and the caption window is present, so a WebEx build that exposes captions through AX never captures the screen.
- The OCR reader needs the macOS Screen Recording permission.
  Steno asks for it once, the first time the caption window appears; without it the reader returns nothing, which is today's behavior.
- The overlay reader never reads WebEx chat: it does not descend into a text area, the conversation-history list, or a chat message cell.
- The WebEx diagnostic lists every attribute of the caption window and its descendants, walks element arrays other than `AXChildren`, and records the last OCR outcome.
- Once per WebEx process, the diagnostic sets `AXManualAccessibility` on the WebEx app element and records the result and whether the caption window gained children.
  This is Steno's only Accessibility write; the user approved it to learn whether WebEx's embedded Chromium exposes the caption text to an assistive client that asks.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Live transcript capture excludes chat panels and allows a screen-text fallback for WebEx captions that have no Accessibility element; the deterministic extraction contract adds the 46.9 caption window and the fallback's place in the reader order.

## Impact

- New `Sources/StenoCore/Capture/Sources/WebexCaptionOCR.swift` (ScreenCaptureKit, Vision, Synchronization; system frameworks only, no package dependency).
- `Sources/StenoCore/Capture/Sources/WebexMeetingSource.swift`: `findCaptionWindow`, chat exclusion in the overlay reader, OCR as the last reader.
- `Sources/StenoCore/Capture/AX/AXReading.swift`: the `AXNode` seam gains `frame`, `pid`, attribute enumeration, and element-array reads.
- `Sources/StenoCore/Capture/Sources/WebexCaptureDiagnostics.swift`: attribute section, Chromium probe, OCR outcome.
- New permission: Screen Recording, prompted by macOS. Like Accessibility, the grant keys on the code signature, so an ad-hoc rebuild may require re-granting.
- No settings, file format, or other-platform change.
