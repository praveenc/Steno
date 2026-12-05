## 1. Fix

- [x] 1.1 Property test: Stop is offered exactly while a session is live, over derived `CapturePillState` samples
- [x] 1.2 Confirm it fails with the old recording-only predicate
- [x] 1.3 Add `CapturePillState.offersStop` and use it in the menu bar panel and the capture detail view
- [x] 1.4 Fault-inject `noCaptions` to false and confirm the test fails
- [x] 1.5 Regenerate and review the `menubar-no-captions` snapshot, light and dark

## 2. Spec

- [x] 2.1 MODIFIED delta of "Menu bar status item" with the no-captions scenario
- [x] 2.2 `openspec validate fix-menu-bar-stop --strict`
