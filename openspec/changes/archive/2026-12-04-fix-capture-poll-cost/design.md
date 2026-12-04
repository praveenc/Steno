## Context

- Measured with a harness that runs StenoCore's real `CompositeMeetingSource` against the live apps and counts reads through a wrapping node (2026-12-02 and 12-03, Zoom 7.2.5, Slack 4.53.292, macOS 26.7.3).
- One idle-Zoom poll: 7,510 reads of 1,305 distinct values, at most 11 reads of one value; `hasConnectedTime` alone walked 846 nodes, twice (one marker per walk).
- Of the distinct values, 906 of 910 (screen unlocked, after the self-child fix) sit under the app's two menu bars.
- With the screen locked, `kAXChildrenAttribute` of the Zoom, Slack, and Finder roots starts with an element `CFEqual` to the root, and `kAXWindowsAttribute` returns only that element; a fresh process sees the same.

## Goals / Non-Goals

**Goals:**

- The poll's main-thread cost back to a few percent with Zoom and Slack open, idle or in a meeting.
- Readers see exactly the tree they saw before, minus menu bars and self-references.

**Non-Goals:**

- Moving the Accessibility walk off the main thread.
- Changing what any reader looks for.

## Decisions

### A per-poll cache in front of every capture root

`CachedAXNode` wraps a node and reads each attribute, child list, and window list at most once, caching a missing value too.
`axAppRoot` builds a new one each call, so nothing outlives a poll.
Alternative: share results between readers by passing found nodes.
Rejected: it couples the readers, and each reader's walk stays independently testable through `AXNode`.
Alternative: cache across polls.
Rejected: captions change between polls.

### Capture roots leave out menu bars

`CachedAXNode(dropsMenuBars: true)` filters children and windows whose role is `AXMenuBar`, at every level.
No reader marker (caption tables, connected time, Leave Huddle, Transcript, meeting info) appears under a menu bar in any of the nine saved dumps; the WebEx dump shows `Start or stop closed captions` there, and the WebEx and Zoom diagnostics use roots that keep menu bars.
Alternative: lower the depth caps.
Rejected: Slack's captions sit 15 to 18 levels down.

### A self-referencing child is dropped at the source

`AXElementNode` filters a child or window `CFEqual` to its own element.
Alternative: detect cycles in each reader.
Rejected: every walk would need it; the root is the only self-reference seen.

## Risks / Trade-offs

- [A future meeting app puts a needed marker under its menu bar] → That reader would miss it; the diagnostics still dump menu bars, so the next miss shows where it went.
- [The cache holds a node's values for the whole poll] → A value that changes mid-poll is read once, as with a single walk; polls are 1.5 seconds apart.

## Notes moved from STATUS.md (2026-12-04)

STATUS.md summarized the cost before this change as 18 to 33 percent of the main thread with Zoom and Slack idle, and 370 ms per poll with the screen locked; the proposal's figures are the measured ones.
Sizing for moving the walk off the main thread (2026-11-22): a WebEx meeting tree is about 840 nodes and one AX read on this Mac takes 0.2 to 1.1 ms, so a meeting poll could block the main thread for 0.2 to 0.9 seconds.
