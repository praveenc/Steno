# Tasks

## 1. Lift surface selection into the app model

- [x] 1.1 Add an observable `surface: Surface` (default `.notes`) to `AppModel`.
- [x] 1.2 Change `RootView` to accept an injected `AppModel` and bind the sidebar `List(selection:)` to `model.surface`; keep a default-constructing initializer for previews/tests.

## 2. Own the model and add the command

- [x] 2.1 In `StenoApp`, create the `AppModel` once and pass it to `RootView`.
- [x] 2.2 Add `.commands { CommandGroup(replacing: .appSettings) { Button("Settings…") { model.surface = .settings }.keyboardShortcut(",") } }` to the scene.

## 3. Tests and verification

- [x] 3.1 Add a test that `AppModel.surface` defaults to `.notes` and that setting it to `.settings` sticks (the command's effect is a plain assignment on the shared model).
- [x] 3.2 `swift build` and `swift test` green on the host.
- [x] 3.3 Rebuild and reinstall the bundle; verify Command+, selects Settings and the menu item appears with the shortcut.

## 4. Ship

- [x] 4.1 Sensitive-file check, then commit on the feature branch inside the git-ops container.
- [x] 4.2 Archive the change and update STATUS.md.
