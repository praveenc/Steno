## 1. Introduce the AXNode seam

- [x] 1.1 Define the `AXNode` protocol (role, desc, title, valueText, attribute(_:), children, windows) in the Capture/AX module
- [x] 1.2 Add `AXElementNode`, the production adapter wrapping `AXUIElement`, implementing each member with the existing `AXUIElementCopyAttributeValue` calls
- [x] 1.3 Rewrite the `AXReading.swift` free helpers (`axRole`, `axDesc`, `axTitle`, `axValueText`, `findElement` overloads) to operate on `AXNode`, and make `axAppRoot(bundleId:)` return an `AXElementNode?`

## 2. Port the readers to the seam (behavior-preserving)

- [x] 2.1 Port `ZoomMeetingSource` readers to `AXNode`, keeping attribute reads, traversal order, and depth caps identical
- [x] 2.2 Port `WebexMeetingSource` readers (panel, hub cells, overlay, meeting-window detection) to `AXNode`, preserving the value-then-title fallback
- [x] 2.3 Port `SlackMeetingSource` readers (labeled container, combined-caption fallback, cross-window search, huddle-window classification) to `AXNode`
- [x] 2.4 Port `SlackCaptureDiagnostics` tree rendering to `AXNode`
- [x] 2.5 Confirm `swift build` succeeds and the existing 295 tests still pass unchanged

## 3. Test fixtures and reader tests

- [x] 3.1 Add `FakeAXNode` (value-type in-memory tree) and small factory helpers to the test target
- [x] 3.2 Zoom: fixtures and tests for the caption table read, the screen-share connected-time active signal, title selection, and meeting-id parsing
- [x] 3.3 WebEx: fixtures and tests for panel, hub-cell, and overlay caption reads plus the panel > hub > overlay preference, and meeting-window detection
- [x] 3.4 Slack: fixtures and tests for the labeled container read, the combined-caption fallback, the cross-window panel case, and rejection of post-call / browser windows
- [x] 3.5 Run `swift build` and `swift test` on the host; confirm all suites pass

## 4. Ship

- [ ] 4.1 Sensitive-file check, then commit inside the git-ops container with a conventional message
- [ ] 4.2 Archive the change and update STATUS.md
