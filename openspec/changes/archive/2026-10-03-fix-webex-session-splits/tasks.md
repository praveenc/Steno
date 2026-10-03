## 1. Session continuity

- [x] 1.1 Add `"webex multitasking floating window"` and `"webex"` to `TitleHygiene.junk`
- [x] 1.2 Make `CaptureSession.title` a `var`; in `SessionCoordinator.advance`, when no switch fires and the session title is the fallback while the observation's cleaned title is real, adopt it on `current` and return the updated session as `.continued`
- [x] 1.3 `CaptureTests`: replay subject, chrome, subject, chrome, subject with `Call duration` climbing; expect one start and continuations only; a session started under the chrome title adopts the subject; a real-titled session still switches on a different real title
- [x] 1.4 `CaptureEngineTests`: chrome then subject observations finalize once with the subject in the sidecar
- [x] 1.5 Fault-inject 1.3 and 1.4

## 2. Reader

- [x] 2.1 `findMeetingWindow` prefers a candidate whose cleaned title is real, then the richer subtree
- [x] 2.2 Strip trailing colons from `floatLabelDenylist` and compare against the lowercased speaker. Exact match, not the old prefix match: with colons gone, a prefix check rejected real speakers named Urlich or Hostetler
- [x] 2.3 `AXReaderTests` with fixtures from the 2026-10-02 dump: subject window chosen over a richer chrome window; floating window alone yields the fallback title; `Access Code: ...` overlay row yields no caption; `Status: Connected` and `Host: Jane Doe` rows yield no caption
- [x] 2.4 Fault-inject 2.3

## 3. Diagnostic

- [x] 3.1 Raise `maxDepth` to 40 and `maxNodes` to 20000; mark the chosen window in the dump. Also walk `AXWindows` before `AXChildren`: the 2026-10-02 dump walked children only and showed just the floating window while the Window menu listed the main window too
- [x] 3.2 Trigger the dump when a meeting window exists and the structured readers (panel group, hub cells) found nothing, regardless of what the overlay reader returned
- [x] 3.3 Test the render: a node at depth 30 appears; the chosen window carries the marker
- [x] 3.4 Fault-inject 3.3

## 3b. Version and captions-toggle findings

- [x] 3b.1 Record that the running client is 46.9.0.35800, staged under the WebEx upgrades folder while `/Applications/Webex.app` is a 46.8 stub with the same bundle id; correct the 46.8 references in code comments and artifacts
- [x] 3b.2 Print `enabled=false` in the dump for any node whose `AXEnabled` is false, so the Start or stop closed captions item's state is visible; add `enabled` to the `AXNode` seam with a default of true
- [x] 3b.3 Test the render prints the disabled marker for a disabled menu item and omits it for an enabled one; fault-inject. The live `AXElementNode.isEnabled` read is not unit-testable (it needs a trusted process and a real element); the next dump is its check

## 4. Verify and ship

- [x] 4.1 `Scripts/swift.sh build` warning-free; `Scripts/swift.sh test` green three times; user log line count unchanged
- [x] 4.2 No U+2014 or U+2013 in any touched file
- [x] 4.3 Commit by concern; each commit builds and passes alone
- [x] 4.4 Update `STATUS.md`, stating plainly that WebEx speech capture is still broken until the follow-up reader change
- [x] 4.5 Validate strictly; merge fast-forward to `main`; archive on `main`; commit the archive
- [ ] 4.6 Bundle, reinstall, launch; user re-grants Accessibility and attends a WebEx with captions on; the new dump is the input to the follow-up change
