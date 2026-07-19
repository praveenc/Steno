## 1. Proposal and spec

- [x] 1.1 Write proposal, design, and the meeting-capture spec delta
- [x] 1.2 `openspec validate capture-settings --strict` reports valid

## 2. Capture settings

- [x] 2.1 Add `CaptureSettings` (Codable) with `startWatchingOnLaunch` and clamped `graceWindowSeconds`, defaults on / 60, and load and save to `capture-settings.json`
- [x] 2.2 Add `CaptureSettingsModel` (@Observable) that loads, persists, and fires `onGraceWindowChange`

## 3. Live grace window

- [x] 3.1 Make `SessionCoordinator.graceWindow` a `var` and default it to 60
- [x] 3.2 Default `CaptureEngine` grace window to 60 and add `setGraceWindow` plus a read-only accessor

## 4. App level ownership

- [x] 4.1 Add `AppModel` owning engine, summarizer, and capture settings, with one-time launch wiring and the summarize triggers
- [x] 4.2 `RootView` holds the `AppModel`, wires save-to-summarize and backfill at the shell, and passes shared models down
- [x] 4.3 `RecordView` takes the model, drives the engine, and no longer creates or stops it on disappear
- [x] 4.4 `SettingsView` gains a Capture section with the launch toggle and the grace stepper

## 5. Tests

- [x] 5.1 `CaptureSettings` clamps the grace window and round-trips through save and load
- [x] 5.2 `AppModel.start()` starts polling when configured and permitted
- [x] 5.3 `AppModel.start()` does not poll when auto-start is off, and stays in needs-permission when not trusted
- [x] 5.4 Changing the grace window applies to the live engine

## 6. Validation

- [x] 6.1 `swift build` succeeds with no new package dependency
- [x] 6.2 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test` passes, including the new tests
- [x] 6.3 `openspec validate capture-settings --strict` reports valid
- [x] 6.4 Dash-lint the change and any new source (no em or en dashes)
- [x] 6.5 Rebuild the app bundle via `Scripts/bundle.sh`
