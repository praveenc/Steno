## ADDED Requirements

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

#### Scenario: Capture state changes
- **WHEN** capture changes among permission-needed, not-watching, watching, and recording
- **THEN** every visible shell presentation updates to the corresponding shared label, icon, and semantic state without presenting contradictory status

#### Scenario: Menu bar panel opens
- **WHEN** the user opens Steno from the menu bar
- **THEN** the panel separates current status from quick actions using the same visual language as the main window while preserving every existing action
