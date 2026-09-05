## ADDED Requirements

### Requirement: Non-blocking Notes list refresh
Refreshing the Notes list SHALL NOT block the user interface while it reads the notes and transcripts directories.
The scan reads every note file to resolve summary status and titles, and reads a transcript body whenever no persisted duration is available, so its cost grows with the size of the user's archive and MUST NOT run on the main thread.
A single completed summarization SHALL refresh the list once, not repeatedly, so one user action does not trigger several full scans.

#### Scenario: Refreshing a large archive keeps the interface responsive
- **WHEN** the Notes list refreshes over an archive large enough for the directory scan to take noticeable time
- **THEN** the window stays responsive to scrolling, typing in search, and changing the time window while the scan runs, and the list updates when it completes

#### Scenario: A completed summarization refreshes the list once
- **WHEN** a summarization completes and both the summarizing model and the shell observe the completion
- **THEN** the Notes list performs one refresh for that completion rather than one per observer

#### Scenario: Refresh results stay consistent
- **WHEN** a refresh completes
- **THEN** the listed meetings and their summary status come from the same scan, so a row's title and summary status never come from different passes over the directories

### Requirement: Stable section grouping within a render
The Notes list SHALL evaluate its weekly grouping, filtering, and counts once per render against a single reference instant, so the section list, the section a meeting appears in, and the shown meeting count are derived from the same moment.

#### Scenario: Rendering near a week boundary
- **WHEN** the Notes list renders at an instant close enough to a calendar week boundary that the boundary could be crossed mid-render
- **THEN** the section headers, the section each meeting falls in, and the meeting count all agree, because they are derived from one reference instant
