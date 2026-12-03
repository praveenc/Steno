## Why

Steno's capture poll runs on the main thread every 1.5 seconds, and on 2026-12-02 it took 18 to 21 percent of that thread with Zoom open and no meeting (255 ms per poll); on 2026-11-22 it was 0.8 percent.
A counting harness against live Zoom found three causes.
The readers walk the same tree about six times per poll, and every read crosses into the meeting app: 7,510 reads of 1,305 distinct values on an idle Zoom (110 ms), 7,911 reads in a meeting (275 ms).
The menu bars hold almost all of those values (906 of 910 after the next fix), and no reader looks for anything there.
While the screen is locked, macOS 26.7.3 lists an app root as its own first child and only window, so each walk repeats the root at every level up to its depth cap: idle Zoom grew from 363 to 1,847 nodes, and one uncached poll took 0.9 to 1.0 seconds (2026-12-03 00:20 to 05:58, screen locked).

## What Changes

- Each poll reads every Accessibility value at most once: the capture root is a per-poll cache, rebuilt on the next poll.
- Capture roots leave out menu bars; diagnostic dumps keep them, since a WebEx menu item's state is evidence.
- A child or window equal to its own parent is dropped.
- Not in this change: moving the poll off the main thread.

## Capabilities

### New Capabilities

(none)

### Modified Capabilities

- `meeting-capture`: Live transcript capture reads the meeting app's Accessibility tree at most once per value per poll, outside its menu bars, and survives a self-referencing root.

## Impact

- `Sources/StenoCore/Capture/AX/AXReading.swift`: `CachedAXNode`, `axAppRoot(bundleId:includeMenuBars:)`, `AXElementNode.selfFree`.
- `Sources/StenoCore/Capture/Sources/ZoomMeetingSource.swift`, `WebexMeetingSource.swift`: diagnostic roots keep menu bars.
- New `Tests/StenoTests/CachedAXNodePropertyTests.swift`.
- No setting, file, or permission change.
