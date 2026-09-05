# app-shell Specification

## Purpose
The app-shell capability defines how Steno launches and how the user moves between its top-level surfaces. It guarantees a single-process macOS app that opens one main window and presents exactly three navigable surfaces (Record, Notes, and Settings), giving every later feature a stable, testable place to live.
## Requirements
### Requirement: Single-process app launch
Steno SHALL launch as a single-process macOS application that presents one main window on startup, with no separate background service or helper process.

#### Scenario: Cold launch shows the main window
- **WHEN** the user launches Steno for the first time
- **THEN** a single main window appears with the Notes surface selected by default

### Requirement: Primary navigation surfaces
The app SHALL present exactly two navigable surfaces (Notes and Settings) from the main window, and the user SHALL be able to switch between them.

#### Scenario: Navigate to the Notes surface
- **WHEN** the user selects Notes from the navigation sidebar
- **THEN** the main content area displays the Notes surface

#### Scenario: Navigate to the Settings surface
- **WHEN** the user selects Settings from the navigation sidebar
- **THEN** the main content area displays the Settings surface

### Requirement: Per-user data location
Steno SHALL store all of its persistent data (meeting transcripts, summaries, capture settings, summarization settings, and onboarding state) under a single per-user base directory in the user's home folder (`~/.steno`), rather than in the macOS Application Support directory or inside the app bundle, so the data stays in one place that is easy to reach and is untouched by reinstalling the app.

#### Scenario: Default data paths resolve under the home base directory
- **WHEN** Steno resolves any default data path (transcripts, summaries, or a settings file)
- **THEN** that path is located under the `~/.steno` base directory in the user's home folder

#### Scenario: Data survives replacing the app bundle
- **WHEN** the app bundle is removed or replaced
- **THEN** the user's transcripts, summaries, and settings under `~/.steno` are unaffected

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

### Requirement: Menu bar status item
Steno SHALL present an always-present macOS menu bar item while the app is running. The menu bar icon SHALL reflect the current capture state (needs permission, not watching, watching, or recording). The item SHALL open a popover showing the current capture status, and while recording the active meeting's title and a running elapsed time, along with quick actions to open the main Steno window, summarize the last saved transcript, reveal the transcripts folder, and open Settings. The menu bar item SHALL NOT offer a manual capture start control. The app SHALL keep its dock icon and main window; the menu bar item is additive.

#### Scenario: Menu bar icon reflects the capture state
- **WHEN** Steno is watching for a meeting
- **THEN** the menu bar icon shows the watching state, and it shows a recording state while a meeting is being captured

#### Scenario: Menu bar popover shows status and actions
- **WHEN** the user opens the menu bar item
- **THEN** the popover shows the current capture status and offers actions to open the main window, summarize the last transcript, reveal the transcripts folder, and open Settings

#### Scenario: Opening the main window from the menu bar
- **WHEN** the user chooses to open Steno from the menu bar popover
- **THEN** the main Steno window is brought to the front

### Requirement: Polished native shell
The main window SHALL retain its two-destination `NavigationSplitView` while presenting a compact Steno identity, a clearly selected sidebar destination, a consistent sidebar width, and a native detail surface.
These visual refinements SHALL NOT add a navigation destination or change which surface opens at launch.

#### Scenario: Main window opens
- **WHEN** the user opens Steno
- **THEN** the sidebar presents Steno identity and the existing Notes and Settings destinations, with Notes selected using a clear native selection treatment

#### Scenario: User selects Settings
- **WHEN** the user selects Settings from the sidebar or invokes Command+,
- **THEN** Settings becomes the selected destination without opening a new window or changing the shell structure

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

