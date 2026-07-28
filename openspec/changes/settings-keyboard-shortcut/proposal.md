## Why

Every well-behaved macOS app opens its settings with Command+,. Steno does not: its Settings
surface is only reachable by clicking the Settings row in the sidebar. Users reflexively press
Command+, and nothing happens, which reads as a missing basic.

Steno's Settings is an in-window surface, not a separate window, so the fix is not the SwiftUI
`Settings` scene (which would open a second window and duplicate the surface). Instead the
standard application Settings menu item, which macOS wires to Command+,, should select the
in-window Settings surface.

## What Changes

- Add the standard "Settings…" application menu item with the Command+, shortcut. Invoking it
  selects the in-window Settings surface in the main window.
- Lift the app's surface selection into the app-wide `AppModel` so the menu command (defined at
  the Scene level) and the sidebar both drive one source of truth. `AppModel` is created once at
  the app entry point and injected into the shell, rather than owned privately by the shell, so
  the command can reach it.

## Impact

- Affected specs: `app-shell` (a new requirement for the standard Settings shortcut).
- Affected code: `StenoApp` (own the `AppModel`, add the `.commands` Settings item), `RootView`
  (accept the injected model, bind the sidebar selection to `model.surface`). No change to
  capture, summarization, or persisted data.
