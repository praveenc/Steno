## ADDED Requirements

### Requirement: Meeting-first row hierarchy
Each populated Notes row SHALL make the meeting title the strongest text, present platform, date, time, and duration as secondary metadata, and communicate summary availability with an icon or label rather than a color-only dot.
Long titles SHALL yield space before fixed metadata and essential actions overlap or disappear.

#### Scenario: Summarized meeting is listed
- **WHEN** a meeting with a summary appears in Notes
- **THEN** its title leads the row, its metadata remains visually secondary, and its summary-ready state is identifiable without relying only on color

#### Scenario: Long meeting title is listed
- **WHEN** a meeting title exceeds the available row width
- **THEN** the title truncates predictably while fixed metadata and the essential row action remain legible and do not overlap

### Requirement: Contextual meeting actions
Each meeting row SHALL keep one action appropriate to its current summary state easy to reach and SHALL visually subordinate the other existing actions.
All existing Summarize, Re-summarize, Transcript, and Summary actions SHALL remain available through visible controls, pointer hover or keyboard focus where used, and a native context menu or accessibility action.

#### Scenario: Meeting has no summary
- **WHEN** an unsummarized meeting row is shown
- **THEN** Summarize is the primary row action and Transcript remains available as a secondary action

#### Scenario: Meeting has a summary
- **WHEN** a summarized meeting row is shown
- **THEN** opening the summary is the primary row action and Re-summarize and Transcript remain available as secondary actions

#### Scenario: User does not use a pointer
- **WHEN** the user navigates a meeting row by keyboard or VoiceOver
- **THEN** every action available to a pointer user remains discoverable and operable

### Requirement: Structured Notes controls and sections
The Notes count, time-window picker, search, weekly section label, date range, and section count SHALL form a compact and consistently aligned hierarchy above and within the existing list.
The visual treatment SHALL preserve the current filtering, search, grouping, ordering, and count behavior.

#### Scenario: Filtered list is shown
- **WHEN** the user applies a time window or search query
- **THEN** the controls and resulting count remain visually associated with the list and each week header clearly separates its label, range, and meeting count

### Requirement: Distinct Notes empty states
Notes SHALL use concise, visually consistent, and semantically distinct empty presentations for no recorded meetings, no search result, and no meeting in the selected time window.
The no-meetings state SHALL retain Steno identity without relying on a decorative shadow or oversized illustration.

#### Scenario: No meetings exist
- **WHEN** the transcript list is empty
- **THEN** Notes presents the Steno mark, a concise no-meetings message, and capture guidance

#### Scenario: Search has no result
- **WHEN** a nonempty search matches no meeting
- **THEN** Notes presents a search-specific empty state rather than capture guidance

#### Scenario: Time window is empty
- **WHEN** a selected time window contains no meeting and search is empty
- **THEN** Notes names the selected window and points to All using a calendar-specific empty state

### Requirement: Integrated Notes activity feedback
Capture status and non-idle summarization status SHALL appear in a coherent upper status region of Notes rather than in visually disconnected top and bottom bars.
The existing summarization progress, result text, failure reason, configuration guidance, and open-summary action SHALL remain available.

#### Scenario: Summarization begins
- **WHEN** a meeting starts summarizing while Notes is visible
- **THEN** an indeterminate progress state appears near the capture and list controls without moving meeting rows unpredictably

#### Scenario: Summarization finishes or fails
- **WHEN** summarization reaches a terminal state
- **THEN** Notes shows the existing outcome and contextual action in the same status region with an icon and label appropriate to the outcome
