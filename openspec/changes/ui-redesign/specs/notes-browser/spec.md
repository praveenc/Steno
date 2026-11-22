## MODIFIED Requirements

### Requirement: Open a transcript or its summary
The Notes surface SHALL let the user preview a meeting's transcript in Quick Look without leaving Steno, reveal the transcript file in the Finder, and open its summary when one exists.
Quick Look SHALL be reachable from a transcript button on each row, the Space key on the selected row, and the row's context menu.

#### Scenario: Reveal a transcript
- **WHEN** the user chooses to reveal a listed meeting's transcript
- **THEN** the transcript file is shown in the Finder

#### Scenario: Preview a transcript
- **WHEN** the user presses a row's transcript button, presses Space on the selected row, or chooses Quick Look Transcript from its context menu
- **THEN** the meeting's transcript opens in a Quick Look preview

#### Scenario: Open a summary
- **WHEN** the user chooses to open a listed meeting's summary and a summary exists
- **THEN** the summary file is opened

### Requirement: Summarization status and progress in Notes
The Notes surface SHALL show an indeterminate progress indicator and a "Summarizing" label on the row being summarized while that summarization runs.
A failed summarization SHALL show a banner above the list with the failure reason, and a summarization that cannot run because no provider is configured SHALL show a banner saying a provider key or sign-in is needed, with a control that opens the AI Provider section of the in-window Settings page.
The user SHALL be able to dismiss either banner; a later failure SHALL show again.
A successful run SHALL update the meeting's row to its summary-ready state, and no status bar SHALL be left on screen after a run finishes.

#### Scenario: Progress while summarizing
- **WHEN** a summarization is running
- **THEN** the row being summarized shows a running indicator and a "Summarizing" label

#### Scenario: Failure is visible
- **WHEN** a summarization fails
- **THEN** the Notes surface shows a banner with a failure message that includes the reason

#### Scenario: Missing key is visible
- **WHEN** a summarization cannot run because no provider key is configured
- **THEN** the Notes surface shows a banner saying a provider key must be added

#### Scenario: Open Settings from the provider banner
- **WHEN** the provider banner shows and the user presses Open Settings
- **THEN** the main window shows the Settings page with the AI Provider section selected

#### Scenario: Success is visible with a way to open the summary
- **WHEN** a summarization finishes and writes a summary
- **THEN** the meeting's row shows its summary-ready control, which opens the summary

#### Scenario: A finished run leaves no status bar
- **WHEN** a summarization finishes, is skipped, or its banner is dismissed
- **THEN** no summarization status bar remains above the list

### Requirement: Filter meetings by search
The window SHALL provide one meeting search field in the toolbar on every page, which filters the listed meetings by title and platform, case-insensitively, and SHALL show a no-results state when no meeting matches the search.
Typing in the search field while Settings shows SHALL switch the window to the Notes surface, so the matching meetings appear.

#### Scenario: Search filters the list
- **WHEN** the user types text into the toolbar search field
- **THEN** only meetings whose title or platform contains that text, ignoring case, remain listed

#### Scenario: No matches shows a no-results state
- **WHEN** a search matches no meeting
- **THEN** the Notes surface shows a no-results state rather than an empty list

#### Scenario: Searching from Settings shows the matches
- **WHEN** the Settings page shows and the user types in the search field
- **THEN** the window shows the Notes surface listing the meetings that match

### Requirement: Filter meetings by time window
The Library sidebar items SHALL be the time-window filter: All Meetings, This Week, and This Month, defaulting to All Meetings on the first launch and restoring the last selection on relaunch. The filter SHALL narrow the listed meetings to those whose start time falls in the selected window before the weekly grouping and any search are applied. When a window other than All Meetings hides every meeting and no search is active, the Notes surface SHALL show a distinct empty state that names the window and points at All Meetings rather than a blank list.

#### Scenario: This Week narrows the list
- **WHEN** the user selects This Week
- **THEN** only meetings whose start time falls in the calendar week containing today remain listed

#### Scenario: This Month narrows the list
- **WHEN** the user selects This Month
- **THEN** only meetings whose start time falls in the calendar month containing today remain listed

#### Scenario: All shows every meeting
- **WHEN** the user selects All Meetings
- **THEN** every recorded meeting is listed, as before

#### Scenario: A window that hides everything shows a labeled empty state
- **WHEN** the selected window hides every meeting and no search is active
- **THEN** the Notes surface shows an empty state that names the window and points at All Meetings, rather than a blank list

### Requirement: Show meeting counts
The Notes surface SHALL show the number of meetings currently shown, after the Library item, any search, and the no-summary filter are applied, in the window subtitle, and SHALL show the number of meetings in each weekly section on that section's header.
A stats strip pinned above the list SHALL show, for the meetings in the selected Library item and search, how many there are, their total and average known length, and how many have no summary.
Meetings with no known length SHALL count toward the meeting total but not toward the time figures, and the average SHALL read None when no meeting has a known length.

#### Scenario: The stat line reflects the shown meetings
- **WHEN** the Notes surface lists meetings under the current Library item and search
- **THEN** the window subtitle shows the total number of meetings currently shown

#### Scenario: Each week header shows its meeting count
- **WHEN** a weekly section lists one or more meetings
- **THEN** that section's header shows how many meetings it contains

#### Scenario: The stats strip summarizes the selection
- **WHEN** the Notes surface lists meetings
- **THEN** the stats strip shows their count, total known length, average known length, and the number with no summary

### Requirement: Contextual meeting actions
Each meeting row SHALL show one trailing control for its current summary state, a Summary control that opens the note when one exists or a Summarize control when not, plus a transcript preview button; the row SHALL show no overflow menu button.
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

### Requirement: Structured Notes controls and sections
The stats strip, weekly section label, date range, week number, and section count SHALL form a compact and consistently aligned hierarchy above and within the list, with each week header on one line.
Each row SHALL lead with a date tile (weekday over day number) shown once per day, so later meetings on the same day keep the tile's space without repeating it.
The visual treatment SHALL preserve the current filtering, search, grouping, ordering, and count behavior.

#### Scenario: Filtered list is shown
- **WHEN** the user selects a Library item, applies a search, or turns on the no-summary filter
- **THEN** the stats strip and the window subtitle stay associated with the list, and each week header clearly separates its label, range, and meeting count

#### Scenario: Several meetings on one day
- **WHEN** a week lists more than one meeting on the same day
- **THEN** only the first of them shows the date tile, and the titles stay aligned

### Requirement: Distinct Notes empty states
Notes SHALL use concise, visually consistent, and semantically distinct empty presentations for no recorded meetings, no search result, no meeting in the selected time window, and no unsummarized meeting while the no-summary filter is on.
The no-meetings state SHALL retain Steno identity without relying on a decorative shadow or oversized illustration.

#### Scenario: No meetings exist
- **WHEN** the transcript list is empty
- **THEN** Notes presents the Steno mark, a concise no-meetings message, and capture guidance

#### Scenario: Search has no result
- **WHEN** a nonempty search matches no meeting
- **THEN** Notes presents a search-specific empty state rather than capture guidance

#### Scenario: Time window is empty
- **WHEN** a selected time window contains no meeting and search is empty
- **THEN** Notes names the selected window and points to All Meetings using a calendar-specific empty state

#### Scenario: Every meeting has a summary
- **WHEN** the no-summary filter is on and every meeting in the selection has a summary
- **THEN** Notes says every meeting has a summary and offers Show All Meetings, which turns the filter off

### Requirement: Integrated Notes activity feedback
Capture status SHALL appear in the toolbar's status capsule, and summarization feedback SHALL appear on the row being summarized and, for a failed or unconfigured run, in a banner directly above the list, rather than in bars stacked above the list.
The existing summarization progress, failure reason, configuration guidance, and open-summary action SHALL remain available.

#### Scenario: Summarization begins
- **WHEN** a meeting starts summarizing while Notes is visible
- **THEN** its row shows an indeterminate progress state in place of its trailing control, without moving other rows

#### Scenario: Summarization finishes or fails
- **WHEN** summarization reaches a terminal state
- **THEN** a success updates the row's control, and a failure or missing provider shows a banner above the list with an icon, a label, and its contextual action

## ADDED Requirements

### Requirement: Filter meetings with no summary
The stats strip's No summary figure SHALL be a toggle that narrows the list to meetings with no summary, after the Library item and search are applied, and SHALL drop week sections left empty.
While the filter is on, the figure SHALL appear selected and the window subtitle SHALL say the count is of meetings with no summary.
The stats strip figures SHALL keep counting the full selection while the filter is on, so they do not change when it toggles.

#### Scenario: Turning on the filter
- **WHEN** the user turns on the No summary toggle
- **THEN** only meetings without a summary remain listed, weeks with none are dropped, the toggle appears selected, and the subtitle reads "N meetings with no summary"

#### Scenario: Turning off the filter
- **WHEN** the user turns the toggle off
- **THEN** every meeting in the Library item and search is listed again

#### Scenario: Stats hold still
- **WHEN** the user toggles the filter
- **THEN** the stats strip's figures do not change
