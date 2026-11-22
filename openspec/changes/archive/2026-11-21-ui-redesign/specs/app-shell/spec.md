## MODIFIED Requirements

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
A Settings button in a footer bar under the sidebar SHALL show the Settings page in the main window, and pressing it again while Settings shows SHALL return to the Notes surface.
Selecting any Library item while Settings shows SHALL return to the Notes surface.
No Library item SHALL appear selected while Settings shows.

#### Scenario: Navigate to the Notes surface
- **WHEN** the user selects a Library item from the sidebar
- **THEN** the main content area displays the Notes surface narrowed to that item's time window

#### Scenario: Navigate to the Settings surface
- **WHEN** the user presses the Settings button in the sidebar footer
- **THEN** the main content area displays the Settings page and no Library item is selected

#### Scenario: Return from Settings
- **WHEN** Settings shows and the user selects a Library item or presses the Settings button again
- **THEN** the main content area displays the Notes surface

#### Scenario: Library items show their counts
- **WHEN** the sidebar shows
- **THEN** All Meetings, This Week, and This Month each show the number of meetings in their time window, all computed from one reference instant

### Requirement: Menu bar status item
Steno SHALL present an always-present macOS menu bar item while the app is running. The menu bar icon SHALL reflect the current capture state (needs permission, not watching, watching, or recording). The item SHALL open a panel showing the current capture status, and while recording the active meeting's title and a running elapsed time, along with quick actions to open the main Steno window, summarize the last saved transcript, reveal the transcripts folder, open Settings, and quit Steno. While a meeting is recording the panel SHALL also offer Stop Recording, which ends the session exactly like a natural meeting end, and while Accessibility permission is missing it SHALL offer a grant action. The menu bar item SHALL NOT offer a manual capture start control. The app SHALL keep its dock icon and main window; the menu bar item is additive.

#### Scenario: Menu bar icon reflects the capture state
- **WHEN** Steno is watching for a meeting
- **THEN** the menu bar icon shows the watching state, and it shows a recording state while a meeting is being captured

#### Scenario: Menu bar popover shows status and actions
- **WHEN** the user opens the menu bar item
- **THEN** the panel shows the current capture status and offers actions to open the main window, summarize the last transcript, reveal the transcripts folder, open Settings, and quit

#### Scenario: Opening the main window from the menu bar
- **WHEN** the user chooses to open Steno from the menu bar panel
- **THEN** the main Steno window is brought to the front

#### Scenario: Stop Recording from the menu bar
- **WHEN** a meeting is recording and the user chooses Stop Recording in the menu bar panel
- **THEN** the session is finalized, its transcript is saved and handed to summarization like a natural end, and Steno keeps watching for the next meeting

#### Scenario: Stop Recording only while recording
- **WHEN** no meeting is recording
- **THEN** the menu bar panel offers no Stop Recording action

### Requirement: Polished native shell
The main window SHALL use a two-column `NavigationSplitView`: the Library sidebar with its footer bar, and the current page in the detail column.
The window title SHALL name the selected Library item and the subtitle SHALL show the number of meetings shown, while the Notes surface shows; on the Settings page the title SHALL read Settings.
The toolbar SHALL hold the capture status capsule in its center on both pages, a Refresh button bound to Command-R on the Notes surface, and the meeting search field on both pages.
These refinements SHALL NOT open a second window for Settings.

#### Scenario: Main window opens
- **WHEN** the user opens Steno
- **THEN** the sidebar presents the Library items with All Meetings or the restored item selected using a clear native selection treatment, and the window title names that item

#### Scenario: User selects Settings
- **WHEN** the user presses the sidebar's Settings button or invokes Command+,
- **THEN** Settings becomes the page shown in the main window without opening a new window

#### Scenario: Refresh from the toolbar
- **WHEN** the user presses Refresh or Command-R on the Notes surface
- **THEN** the meeting list is reloaded from the transcripts and notes folders

### Requirement: Consistent shell status presentation
The toolbar status capsule, its detail popover, and the menu bar panel and icon SHALL use the same capture-state vocabulary, icon treatment, typography hierarchy, and semantic colors.
The presentations SHALL continue to derive behavior from the existing shared capture state and SHALL NOT add a manual start control.
Every presentation SHALL read one shared derived capture state rather than deriving its own, so no two visible presentations can disagree about the current state.

#### Scenario: Capture state changes
- **WHEN** capture changes among permission-needed, not-watching, watching, and recording
- **THEN** every visible shell presentation updates to the corresponding shared label, icon, and semantic state without presenting contradictory status

#### Scenario: Menu bar panel opens
- **WHEN** the user opens Steno from the menu bar
- **THEN** the panel separates current status from quick actions using the same visual language as the main window while preserving every existing action

#### Scenario: Multiple presentations are visible at once
- **WHEN** the capture state changes while both the toolbar capsule and the menu bar icon are visible
- **THEN** both reflect the same state, because both read the one derived state rather than computing it separately
