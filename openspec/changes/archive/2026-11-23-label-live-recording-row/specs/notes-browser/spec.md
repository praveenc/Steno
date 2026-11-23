## MODIFIED Requirements

### Requirement: Contextual meeting actions
Each meeting row SHALL show one trailing control for its current summary state, a Summary control that opens the note when one exists or a Summarize control when not, plus a transcript preview button; the row SHALL show no overflow menu button.
The meeting Steno is recording SHALL instead show a Recording label in place of the summary control, and SHALL offer no summarize or re-summarize action from its row, its context menu, Return, a double-click, or an accessibility action, while its transcript preview and reveal stay available.
Return and a double-click on the selected row SHALL run the same primary action as the trailing control.
The row's native context menu SHALL offer every action: open the summary or summarize, re-summarize when a summary exists, Quick Look the transcript, and reveal the transcript in the Finder; the same actions SHALL be available as accessibility actions.

#### Scenario: Meeting has no summary
- **WHEN** an unsummarized meeting row is shown
- **THEN** Summarize is the row's trailing control and the transcript preview remains available beside it

#### Scenario: Meeting has a summary
- **WHEN** a summarized meeting row is shown
- **THEN** opening the summary is the row's trailing control and Re-summarize and the transcript actions remain available from the context menu

#### Scenario: Keyboard primary action
- **WHEN** a row is selected and the user presses Return or double-clicks it
- **THEN** the summary opens when one exists, otherwise the meeting is summarized

#### Scenario: User does not use a pointer
- **WHEN** the user navigates a meeting row by keyboard or VoiceOver
- **THEN** every action available to a pointer user remains discoverable and operable

#### Scenario: The meeting being recorded is labeled, not summarizable
- **WHEN** the list shows the transcript of the meeting Steno is recording
- **THEN** its row shows a Recording label and no Summarize control, and its context menu, Return, and accessibility actions offer only Quick Look and reveal

#### Scenario: The recording row becomes summarizable when the meeting ends
- **WHEN** the recorded meeting ends and its transcript is saved
- **THEN** its row shows the summary control for its summary state, like any other meeting

## ADDED Requirements

### Requirement: Recording meeting in the list
The Notes surface SHALL recognize the meeting Steno is recording by its transcript file, and SHALL title its row with the live session's captured title when that title is real, so the row matches the capture status capsule instead of showing the file's meeting identifier.
The stats strip's No summary figure and the no-summary filter SHALL NOT count or list the meeting being recorded, because it cannot have a summary yet.

#### Scenario: The row carries the live title
- **WHEN** Steno is recording a meeting titled "Q4 planning with platform leads" whose transcript file is named by meeting identifier "m-1"
- **THEN** the list row for that transcript reads "Q4 planning with platform leads"

#### Scenario: The live meeting is not a meeting with no summary
- **WHEN** Steno is recording a meeting and the user views the stats strip or turns on the No summary filter
- **THEN** the No summary figure does not count it and the filtered list does not show it
