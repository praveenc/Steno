## ADDED Requirements

### Requirement: Stop Recording ignores the stopped meeting
When the user chooses Stop Recording, Steno SHALL end the capture session and finalize its transcript as a natural meeting end does. While that same meeting stays active, Steno SHALL NOT begin a new capture session or transcript for it. Every Stop Recording control (the capture detail view and the menu bar panel) SHALL behave the same. Turning automatic watching off SHALL NOT start this ignore.

#### Scenario: Stop during a live meeting starts no new transcript
- **WHEN** a meeting is being recorded, the user chooses Stop Recording, and the same meeting stays active on later polls
- **THEN** Steno finalizes the transcript once and begins no new session or transcript for that meeting

#### Scenario: Stop from the menu bar behaves the same
- **WHEN** the user chooses Stop Recording in the menu bar panel while the meeting is still live
- **THEN** Steno ends the transcript and ignores that meeting until it ends, as Stop Recording in the capture detail view does

#### Scenario: Turning watching off does not ignore the meeting
- **WHEN** the user turns automatic watching off during a meeting and turns it back on while the same meeting is still live
- **THEN** Steno begins a fresh capture session for that meeting

### Requirement: The ignore after Stop ends with the meeting
The ignore that Stop Recording starts SHALL end when the stopped meeting ends or a different meeting starts. The stopped meeting ends when it is no longer detected past the grace window that holds a live session (the ordinary grace window, or the process-running grace while its platform's process runs). A different meeting is one detected by the signals that split two back-to-back meetings; it SHALL begin a new capture session at once.

#### Scenario: The stopped meeting ending clears the ignore
- **WHEN** the user stopped a live meeting, that meeting is then no longer detected past the grace window, and a meeting later becomes active
- **THEN** Steno begins a new capture session for that meeting

#### Scenario: A different meeting after Stop records
- **WHEN** the user stopped a live meeting and a different meeting is then detected (a different platform, a different non-empty identifier, a different non-empty title, or a connected-time reset)
- **THEN** Steno begins a new capture session for the different meeting at once
