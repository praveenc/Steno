# app-shell Specification

## Purpose
The app-shell capability defines how Steno launches and how the user moves between its top-level surfaces.
It guarantees a single-process macOS app with one main window that presents two pages, the Notes surface and Settings, reached from a Library sidebar and a Settings button in its footer.
It also covers the per-user data location, the standard Settings keyboard shortcut, the menu bar status item, and the shared capture status presentation, giving every feature a stable, testable place to live.
## Requirements
### Requirement: Single-process app launch
Steno SHALL launch as a single-process macOS application that presents one main window on startup, with no separate background service or helper process.
The main window SHALL open on the Notes surface (the meeting list) with the Library item the user last selected, or All Meetings on the first launch.

#### Scenario: Cold launch shows the main window
- **WHEN** the user launches Steno for the first time
- **THEN** a single main window appears showing the Notes surface with All Meetings selected

#### Scenario: Relaunch restores the Library selection
- **WHEN** the user selected This Week, quit Steno, and launches it again
- **THEN** the main window opens on the Notes surface with This Week selected

### Requirement: Primary navigation surfaces
The main window SHALL present exactly two pages: the Notes surface (the meeting list) and Settings.
Its sidebar SHALL be a Library section listing All Meetings, This Week, and This Month in that order, each with a count of the meetings it holds; selecting one SHALL show the Notes surface narrowed to that time window.

#### Scenario: Navigate to the Notes surface
- **WHEN** the user selects a Library item from the sidebar
- **THEN** the main content area displays the Notes surface narrowed to that item's time window

#### Scenario: Library items show their counts
- **WHEN** the sidebar shows
- **THEN** All Meetings, This Week, and This Month each show the number of meetings in their time window, all computed from one reference instant

### Requirement: Settings button navigation
A Settings button in a footer bar under the sidebar SHALL show the Settings page in the main window, and pressing it again while Settings shows SHALL return to the Notes surface.
Selecting any Library item while Settings shows SHALL return to the Notes surface.
No Library item SHALL appear selected while Settings shows.

#### Scenario: Navigate to the Settings surface
- **WHEN** the user presses the Settings button in the sidebar footer
- **THEN** the main content area displays the Settings page and no Library item is selected

#### Scenario: Return from Settings
- **WHEN** Settings shows and the user selects a Library item or presses the Settings button again
- **THEN** the main content area displays the Notes surface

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
Steno SHALL present an always-present macOS menu bar item while the app is running.
The menu bar icon SHALL reflect the current capture state (needs permission, not watching, watching, recording, or no captions).
The menu bar item SHALL NOT offer a manual capture start control.
The app SHALL keep its dock icon and main window; the menu bar item is additive.

#### Scenario: Menu bar icon reflects the capture state
- **WHEN** Steno is watching for a meeting
- **THEN** the menu bar icon shows the watching state, and it shows a recording state while a meeting is being captured

#### Scenario: Menu bar icon shows a meeting with no captions
- **WHEN** a meeting has been live for 15 seconds without a single caption line
- **THEN** the menu bar icon shows the No captions state (the `captions.bubble` symbol), the panel's status reads No captions over "Turn on captions in" and the platform's name, and both return to the recording state when the first caption line arrives

### Requirement: Menu bar panel
The menu bar item SHALL open a panel showing the current capture status, and while recording the active meeting's title and a running elapsed time.
The panel SHALL offer quick actions to open the main Steno window, summarize the last saved transcript, reveal the transcripts folder, open Settings, and quit Steno.
While Accessibility permission is missing, the panel SHALL offer a grant action.

#### Scenario: Menu bar popover shows status and actions
- **WHEN** the user opens the menu bar item
- **THEN** the panel shows the current capture status and offers actions to open the main window, summarize the last transcript, reveal the transcripts folder, open Settings, and quit

#### Scenario: Opening the main window from the menu bar
- **WHEN** the user chooses to open Steno from the menu bar panel
- **THEN** the main Steno window is brought to the front

### Requirement: Menu bar Stop Recording
While a meeting session is live, whether recording or in the No captions state, the menu bar panel SHALL offer Stop Recording.
The panel SHALL offer Stop Recording in exactly the states in which the capture detail view offers it.
Stop Recording SHALL end the session exactly like a natural meeting end.

#### Scenario: Stop Recording from the menu bar
- **WHEN** a meeting is recording and the user chooses Stop Recording in the menu bar panel
- **THEN** the session is finalized, its transcript is saved and handed to summarization like a natural end, and Steno keeps watching for the next meeting

#### Scenario: Stop Recording from the menu bar with no captions
- **WHEN** a meeting has been live for 15 seconds without a single caption line and the user opens the menu bar panel
- **THEN** the panel offers Stop Recording, as the capture detail view does, and choosing it ends the session like a natural meeting end

#### Scenario: Stop Recording only while recording
- **WHEN** no meeting session is live
- **THEN** the menu bar panel offers no Stop Recording action

### Requirement: Polished native shell
The main window SHALL use a two-column `NavigationSplitView`: the Library sidebar with its footer bar, and the current page in the detail column.
The window title SHALL name the selected Library item and the subtitle SHALL show the number of meetings shown, while the Notes surface shows; on the Settings page the title SHALL read Settings.
These refinements SHALL NOT open a second window for Settings.

#### Scenario: Main window opens
- **WHEN** the user opens Steno
- **THEN** the sidebar presents the Library items with All Meetings or the restored item selected using a clear native selection treatment, and the window title names that item

#### Scenario: User selects Settings
- **WHEN** the user presses the sidebar's Settings button or invokes Command+,
- **THEN** Settings becomes the page shown in the main window without opening a new window

### Requirement: Main window toolbar
The toolbar SHALL hold the capture status capsule in its center on both pages, a Refresh button bound to Command-R on the Notes surface, and the meeting search field on both pages.

#### Scenario: Toolbar on each page
- **WHEN** the Notes surface or the Settings page shows
- **THEN** the toolbar shows the capture status capsule in its center and the meeting search field, and on the Notes surface it also shows Refresh

#### Scenario: Refresh from the toolbar
- **WHEN** the user presses Refresh or Command-R on the Notes surface
- **THEN** the meeting list is reloaded from the transcripts and notes folders

### Requirement: Consistent shell status presentation
The toolbar status capsule, its detail popover, and the menu bar panel and icon SHALL use the same capture-state vocabulary, icon treatment, typography hierarchy, and semantic colors.
The presentations SHALL continue to derive behavior from the existing shared capture state and SHALL NOT add a manual start control.
Every presentation SHALL read one shared derived capture state rather than deriving its own, so no two visible presentations can disagree about the current state.

#### Scenario: Capture state changes
- **WHEN** capture changes among permission-needed, not-watching, watching, recording, and no-captions
- **THEN** every visible shell presentation updates to the corresponding shared label, icon, and semantic state without presenting contradictory status

#### Scenario: Menu bar panel opens
- **WHEN** the user opens Steno from the menu bar
- **THEN** the panel separates current status from quick actions using the same visual language as the main window while preserving every existing action

#### Scenario: Multiple presentations are visible at once
- **WHEN** the capture state changes while both the toolbar capsule and the menu bar icon are visible
- **THEN** both reflect the same state, because both read the one derived state rather than computing it separately

