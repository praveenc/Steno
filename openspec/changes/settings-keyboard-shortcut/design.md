## Context

`RootView` owns the surface selection as private view state (`@State private var selection`) and
creates the `AppModel` itself (`@State private var model = AppModel()`). Menu commands in SwiftUI
are declared on the `Scene` (in `StenoApp`) via `.commands { ... }`, above the view tree, so a
command cannot reach `RootView`'s private state directly.

macOS reserves the "Settings…" application menu slot and binds it to Command+, automatically. In
SwiftUI, adding a `Settings` scene fills that slot but opens a separate settings window. Steno's
Settings is an in-window surface, so a separate window would be wrong: it would duplicate the
surface and split the source of truth.

## Goals

- Command+, selects the in-window Settings surface, matching platform convention.
- One source of truth for the current surface, reachable by both the sidebar and the menu.

## Decisions

### Decision: Replace the standard app-settings command, do not add a Settings scene

Use `CommandGroup(replacing: .appSettings) { Button("Settings…") { ... }.keyboardShortcut(",") }`.
This puts the item in its conventional place in the application menu with the conventional
shortcut, and its action selects the in-window Settings surface. It deliberately does not add a
`Settings` scene, because that opens a second window that does not fit Steno's single-window,
in-window-surface model.

Rationale: honors the platform shortcut and menu placement without a second window or a duplicated
Settings surface.

### Decision: Lift surface selection into `AppModel`, own the model at the app entry point

Move the current-surface selection from `RootView`'s private `@State` to an observable property on
`AppModel` (`var surface: Surface`). Create the `AppModel` once in `StenoApp` and inject it into
`RootView`. The sidebar `List(selection:)` binds to `model.surface`; the menu command sets
`model.surface = .settings`.

Rationale: the command lives at the Scene level and must reach the same selection the sidebar
drives. `AppModel` is already the app-wide owner of capture, summarization, and onboarding state, so
the surface selection belongs there too. Owning the model at the entry point (rather than inside the
shell) is the standard way to share it with `.commands`.

## Risks / Trade-offs

- Moving `AppModel` ownership from `RootView` to `StenoApp` touches the entry point. Mitigation:
  `RootView` keeps a default-constructing initializer for previews/tests; the app passes its own
  instance. Behavior is unchanged; only ownership location moves.
- Binding the sidebar to `model.surface` changes selection from `Surface?` to a non-optional with a
  default. The sidebar already defaults to `.notes`; the optional was only ever nil transiently.

## Migration / Rollout

Pure UI/wiring change, no data or settings migration. Rebuild and reinstall the bundle for the
running app to pick up the menu command.
