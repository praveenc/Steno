# Tasks

## 1. Derive the menu bar icon

- [x] 1.1 Add a `menuBarSymbol` computed property to `CapturePillState` returning an SF Symbol name per state.
- [x] 1.2 Add a unit test that each state maps to a non-empty, distinct-where-expected symbol.

## 2. Menu bar view

- [x] 2.1 Add `MenuBarView` in StenoCore over the shared `AppModel`: the brand mark, the live status face (label, or title + running timer while recording), and the quick actions.
- [x] 2.2 Actions: Open Steno (bring the main window forward), Summarize Last Transcript (enabled only when a last saved transcript exists), Show Transcripts Folder, Settings (select the in-window Settings surface and bring the window forward). No manual start control.
- [x] 2.3 Add a small AppKit activation helper to bring the main window to the front; a no-op-safe fallback activates the app when no window exists.

## 3. Wire the scene

- [x] 3.1 In `StenoApp`, add `MenuBarExtra` with a state-driven icon label and `MenuBarView` content, using `.menuBarExtraStyle(.window)`.

## 4. Tests and verification

- [x] 4.1 `swift build` and `swift test` green on the host.
- [x] 4.2 Rebuild and reinstall the bundle; verify the menu bar icon changes with state, the popover shows status and actions, Open Steno focuses the window, and Settings opens the Settings surface.

## 5. Ship

- [x] 5.1 Sensitive-file check, then commit on the feature branch inside the git-ops container.
- [x] 5.2 Archive the change and update STATUS.md.
