## MODIFIED Requirements

### Requirement: Standard Settings keyboard shortcut
Steno SHALL provide the standard macOS application Settings menu item bound to the Command+, shortcut.
Invoking it SHALL select the in-window Settings surface in the main window, rather than opening a separate settings window.
Because Steno keeps running with its menu bar item after the main window is closed, invoking the shortcut SHALL also open or bring forward the main window, so the selected Settings surface is visible rather than changing state in a window that is not on screen.

#### Scenario: Command+, selects Settings
- **WHEN** the user presses Command+, while the main window is active and any surface is shown
- **THEN** the main content area displays the Settings surface

#### Scenario: Command+, with the main window closed
- **WHEN** the user presses Command+, while the app is running with no main window on screen
- **THEN** the main window opens and comes to the front with the Settings surface selected

#### Scenario: Settings menu item is present
- **WHEN** the user opens the application menu
- **THEN** a "Settings…" item is shown in its conventional place with the Command+, shortcut

### Requirement: Consistent shell status presentation
The Notes header, non-Notes toolbar indicator, status detail popover, and menu bar panel SHALL use the same capture-state vocabulary, icon treatment, typography hierarchy, and semantic colors.
The presentations SHALL continue to derive behavior from the existing shared capture state and SHALL NOT add a manual start control.
Every presentation SHALL read one shared derived capture state rather than deriving its own, so no two visible presentations can disagree about the current state.

#### Scenario: Capture state changes
- **WHEN** capture changes among permission-needed, not-watching, watching, and recording
- **THEN** every visible shell presentation updates to the corresponding shared label, icon, and semantic state without presenting contradictory status

#### Scenario: Menu bar panel opens
- **WHEN** the user opens Steno from the menu bar
- **THEN** the panel separates current status from quick actions using the same visual language as the main window while preserving every existing action

#### Scenario: Multiple presentations are visible at once
- **WHEN** the capture state changes while both a main-window status presentation and the menu bar icon are visible
- **THEN** both reflect the same state, because both read the one derived state rather than computing it separately

## REMOVED Requirements

### Requirement: Labeled placeholder content
**Reason**: Obsolete. This requirement existed so the shell was verifiable before any feature logic existed. Both surfaces now ship real content: Notes lists recorded meetings with search, grouping, and per-meeting actions, and Settings presents the General, AI Provider, and Advanced categories. No code path can reach a placeholder, so the requirement describes behavior that cannot occur and its scenario cannot be satisfied on any build.

**Migration**: None needed. No user-facing behavior is lost, because no user could reach a placeholder surface. The `SurfacePlaceholder` view that implemented the requirement is deleted; it was already unreferenced. Surface content is now covered by the `notes-browser`, `summarization-settings`, and `visual-design` capabilities.
