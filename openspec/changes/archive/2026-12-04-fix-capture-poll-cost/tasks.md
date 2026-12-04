## 1. Reproduce

- [x] 1.1 Harness against live Zoom: count reads per poll (7,510 reads of 1,305 values idle; 7,911 in a meeting) and time the poll (110 ms idle, 275 ms in a meeting, 0.9 to 1.0 s with the screen locked)
- [x] 1.2 `CachedAXNodePropertyTests`: uncached polls repeat reads on every generated tree (the bug), and a counting node through the cache must read each value once

## 2. Fix

- [x] 2.1 `CachedAXNode` per poll from `axAppRoot`; properties: same reader results through the cache, each value read once, missing attributes read once, windows distinct from children
- [x] 2.2 Capture roots drop menu bars at every level; diagnostic roots keep them; a WebEx dump still shows the captions toggle
- [x] 2.3 `AXElementNode` drops a child or window equal to its parent; a live read of Steno's own root has none
- [x] 2.4 Fault-inject 2.1 to 2.3 (children, role, and missing values uncached; windows aliased to children; value read as description; menu bars kept, dropped for diagnostics, or not inherited; self-child kept) and confirm each is caught

## 3. Verify and ship

- [x] 3.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; `openspec validate fix-capture-poll-cost --strict`
- [x] 3.2 No U+2014 or U+2013 in any touched file
- [x] 3.3 Harness against live Zoom and Slack, screen locked: poll median 929 to 1,007 ms before, 4 ms after; the Slack fixtures and the 23:15 huddle replay unchanged
- [x] 3.4 Installed 2026-12-04 09:47 with Zoom and Slack open and idle, screen unlocked: `Scripts/measure-poll.sh 30` reads 2.2 percent (28 ms per poll), against 10.8 percent (136 ms) for the build without this change on 2026-12-03. Merged at the owner's request before an in-meeting reading; the first Zoom meeting on this build is that check
- [x] 3.5 Commit by concern on `fix/capture-poll-cost` inside the container
