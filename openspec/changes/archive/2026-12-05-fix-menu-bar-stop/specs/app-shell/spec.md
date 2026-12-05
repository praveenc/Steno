## MODIFIED Requirements

### Requirement: Menu bar status item
Steno SHALL present an always-present macOS menu bar item while the app is running. The menu bar icon SHALL reflect the current capture state (needs permission, not watching, watching, recording, or no captions). The item SHALL open a panel showing the current capture status, and while recording the active meeting's title and a running elapsed time, along with quick actions to open the main Steno window, summarize the last saved transcript, reveal the transcripts folder, open Settings, and quit Steno. While a meeting session is live, whether recording or in the No captions state, the panel SHALL also offer Stop Recording, which ends the session exactly like a natural meeting end, in exactly the states in which the capture detail view offers it, and while Accessibility permission is missing it SHALL offer a grant action. The menu bar item SHALL NOT offer a manual capture start control. The app SHALL keep its dock icon and main window; the menu bar item is additive.

#### Scenario: Menu bar icon reflects the capture state
- **WHEN** Steno is watching for a meeting
- **THEN** the menu bar icon shows the watching state, and it shows a recording state while a meeting is being captured

#### Scenario: Menu bar icon shows a meeting with no captions
- **WHEN** a meeting has been live for 15 seconds without a single caption line
- **THEN** the menu bar icon shows the No captions state (the `captions.bubble` symbol), the panel's status reads No captions over "Turn on captions in" and the platform's name, and both return to the recording state when the first caption line arrives

#### Scenario: Menu bar popover shows status and actions
- **WHEN** the user opens the menu bar item
- **THEN** the panel shows the current capture status and offers actions to open the main window, summarize the last transcript, reveal the transcripts folder, open Settings, and quit

#### Scenario: Opening the main window from the menu bar
- **WHEN** the user chooses to open Steno from the menu bar panel
- **THEN** the main Steno window is brought to the front

#### Scenario: Stop Recording from the menu bar
- **WHEN** a meeting is recording and the user chooses Stop Recording in the menu bar panel
- **THEN** the session is finalized, its transcript is saved and handed to summarization like a natural end, and Steno keeps watching for the next meeting

#### Scenario: Stop Recording from the menu bar with no captions
- **WHEN** a meeting has been live for 15 seconds without a single caption line and the user opens the menu bar panel
- **THEN** the panel offers Stop Recording, as the capture detail view does, and choosing it ends the session like a natural meeting end

#### Scenario: Stop Recording only while recording
- **WHEN** no meeting session is live
- **THEN** the menu bar panel offers no Stop Recording action
