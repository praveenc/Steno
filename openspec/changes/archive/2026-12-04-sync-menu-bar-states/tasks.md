## 1. Verify against the code

- [x] 1.1 Read `CapturePillState` (`noCaptions` case, `label`, `caption`, `systemImage`, `menuBarSymbol`), `AppModel.menuBarSymbol`, `StenoApp`'s `MenuBarExtra`, and `MenuBarView`
- [x] 1.2 Read `CaptureEngine.noCaptionsAfter` and `checkCaptions` for the 15 second threshold and the clear on the first caption

## 2. Spec

- [x] 2.1 MODIFIED delta of Menu bar status item, copied whole from `openspec/specs/app-shell/spec.md`, adding the No captions state and a scenario
- [x] 2.2 `openspec validate sync-menu-bar-states --strict`
- [x] 2.3 No U+2014 or U+2013 in any touched file
