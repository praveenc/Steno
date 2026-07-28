## ADDED Requirements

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
