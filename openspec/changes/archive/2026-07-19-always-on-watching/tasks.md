## 1. Proposal and spec

- [x] 1.1 Write proposal, design, and the app-shell and meeting-capture deltas
- [x] 1.2 `openspec validate always-on-watching --strict` reports valid

## 2. Surfaces

- [x] 2.1 Remove `Surface.record`; leave Notes and Settings
- [x] 2.2 `RootView` defaults selection to Notes and drops the Record detail case

## 3. Status indicator

- [x] 3.1 Add `CapturePillState` with a pure `derive` mapping from engine state
- [x] 3.2 Add the sidebar-footer indicator view (pulsing dot plus label)
- [x] 3.3 Add the popover with live detail, last saved actions, and permission controls
- [x] 3.4 Retire `RecordView`, moving its subviews into the popover

## 4. Self-healing watching

- [x] 4.1 Add `AppModel.refreshAndResume()` and call it from `start()`
- [x] 4.2 Resume on `NSApplication.didBecomeActiveNotification`
- [x] 4.3 Add `CaptureSettingsModel.onStartWatchingChange` and wire start and stop live

## 5. Tests

- [x] 5.1 `AppShellTests` expects the two-surface set
- [x] 5.2 `CapturePillState.derive` maps each phase to the right state
- [x] 5.3 A late permission grant resumes watching via `refreshAndResume`
- [x] 5.4 Toggling the launch setting starts and stops watching live

## 6. Validation

- [x] 6.1 `swift build` succeeds with no new package dependency
- [x] 6.2 `swift test` passes, including the new tests
- [x] 6.3 `openspec validate always-on-watching --strict` reports valid
- [x] 6.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 6.5 Rebuild the app bundle via `Scripts/bundle.sh`
