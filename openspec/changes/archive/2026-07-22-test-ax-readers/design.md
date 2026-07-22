## Context

The AX readers are free functions and static methods that take `AXUIElement` and walk it
with `AXUIElementCopyAttributeValue`. `AXUIElement` can only be produced by the system
(from a running app's pid), so the readers cannot be exercised without a live meeting.
All reads already funnel through six primitives in `AXReading.swift`:
`axValue`/`axString` (attribute reads), `axChildren`, `axWindows`, plus the derived
`axRole`/`axDesc`/`axTitle`/`axValueText`. The `findElement` helpers and every source
build only on those. This makes the seam small and well defined.

## Goals / Non-Goals

**Goals:**
- Make every AX reader unit testable against an in-memory tree, with no live meeting.
- Preserve behavior exactly: same attributes, same traversal order, same depth caps.
- Pin each platform reader's output for its known layouts, including the states earlier
  fixes targeted (Zoom screen-share connected-time signal, Slack cross-window and
  combined-caption fallback, WebEx panel vs hub-cell vs overlay).

**Non-Goals:**
- No change to what is captured at runtime, to detection thresholds, or to the capture
  engine and session coordinator.
- Not moving the AX walk off the main actor (that is a later performance change).
- Not adding a new capture platform.

## Decisions

### A single `AXNode` protocol as the seam
Define:

```
protocol AXNode {
    var role: String { get }
    var desc: String { get }
    var title: String { get }
    var valueText: String { get }
    func attribute(_ name: String) -> String?   // for the few string attrs read by name
    var children: [any AXNode] { get }
    var windows: [any AXNode] { get }            // top-level windows of an app root
}
```

The readers currently call `axString(el, kAXValueAttribute)` and
`axString(el, kAXTitleAttribute)` in a couple of spots (WebEx panel/overlay) that fall
back between value and title. Those become `node.valueText`/`node.title` or a named
`attribute(_:)` read, chosen to reproduce the exact current fallback. The role/desc/
title/value convenience getters map straight onto the protocol.

`children` and `windows` return `[any AXNode]` so the production type and the fake both
satisfy them. The recursion in `findElement`, `findKeywordContainer`, `scan`, `walk`,
etc. changes only its element type, not its logic.

### Production adapter wraps `AXUIElement`
`struct AXElementNode: AXNode` holds an `AXUIElement` and implements each member with the
existing `AXUIElementCopyAttributeValue` calls (moved out of the free functions into this
type). `axAppRoot(bundleId:)` returns an `AXElementNode?`. The readers' public entry
points (`ZoomMeetingSource.currentObservation()` etc.) build the root node and pass it in,
so nothing above the source changes.

### Free-function shims stay for the diagnostics dumper
`SlackCaptureDiagnostics` renders a tree for support. It reads through the same `AXNode`
members, so it works against either a real or a fake node with no special case.

### Test tree is a value type
`struct FakeAXNode: AXNode` with stored role/desc/title/value and `[FakeAXNode]` children,
built with small factory helpers in the test target. Fixtures are assembled in Swift
(not serialized blobs) so they are readable and diffable, and mirror the structures the
`SlackCaptureDiagnostics` renderer prints from real sessions.

## Risks / Trade-offs

- Refactor risk: touching every reader at once. Mitigated by keeping the change
  mechanical (type swap, no logic edits) and by the existing pure-helper tests plus the
  new fixture tests both having to stay green. The host `swift build`/`swift test` and CI
  gate catch a slip.
- `any AXNode` existentials add a small per-node allocation and dynamic dispatch on the
  hot capture path. Acceptable: the walk is already dominated by cross-process AX IPC,
  and this does not change call frequency. If it ever matters, the protocol can be made
  generic later without changing the tests.
- Fixtures encode today's understanding of each platform's tree. When a platform's real
  layout drifts, a fixture can pass while production fails. The `SlackCaptureDiagnostics`
  dumps remain the ground truth for refreshing fixtures; this change does not remove that
  path.
