# notes-browser Specification

## Purpose
TBD - created by archiving change notes-browser. Update Purpose after archive.
## Requirements
### Requirement: Browse recorded meetings
The Notes surface SHALL list recorded transcripts, each showing its title, platform, and date, ordered most recent first, and SHALL show a teaching empty state when no meetings have been recorded.

#### Scenario: Recorded meetings are listed
- **WHEN** the user opens the Notes surface and transcripts exist
- **THEN** each recorded meeting is listed with its title, platform, and date, most recent first

#### Scenario: Empty state when nothing is recorded
- **WHEN** the user opens the Notes surface and no transcripts exist
- **THEN** a labeled empty state explains that recorded meetings will appear here

### Requirement: Summary status per meeting
Each listed meeting SHALL indicate whether a summary already exists for it.

#### Scenario: A summarized meeting is marked
- **WHEN** a listed meeting has a summary file
- **THEN** its row indicates that a summary exists

#### Scenario: An unsummarized meeting is marked
- **WHEN** a listed meeting has no summary file
- **THEN** its row indicates that no summary exists

### Requirement: Summarize from the Notes surface
The Notes surface SHALL let the user summarize or re-summarize any listed meeting through the same best-effort summarization pipeline, and SHALL refresh that meeting's summary status when the run finishes.

#### Scenario: Summarizing a meeting updates its status
- **WHEN** the user triggers Summarize on a listed meeting and the run writes a summary
- **THEN** that meeting's row updates to indicate a summary now exists

#### Scenario: Summarization stays serialized
- **WHEN** the user triggers Summarize while another summarization is running
- **THEN** the new request runs after the current one, one at a time

### Requirement: Open a transcript or its summary
The Notes surface SHALL let the user reveal a meeting's transcript file, and open its summary when one exists.

#### Scenario: Reveal a transcript
- **WHEN** the user chooses to reveal a listed meeting's transcript
- **THEN** the transcript file is shown in the Finder

#### Scenario: Open a summary
- **WHEN** the user chooses to open a listed meeting's summary and a summary exists
- **THEN** the summary file is opened

### Requirement: Summarization status and progress in Notes
The Notes surface SHALL show the current summarization status for every outcome,
and SHALL show an indeterminate progress indicator while a summarization is
running.

#### Scenario: Progress while summarizing
- **WHEN** a summarization is running
- **THEN** the Notes surface shows a running indicator and a "summarizing" label

#### Scenario: Failure is visible
- **WHEN** a summarization fails
- **THEN** the Notes surface shows a failure message that includes the reason

#### Scenario: Missing key is visible
- **WHEN** a summarization cannot run because no provider key is configured
- **THEN** the Notes surface shows that a provider key must be added

#### Scenario: Success is visible with a way to open the summary
- **WHEN** a summarization finishes and writes a summary
- **THEN** the Notes surface indicates the summary is ready and offers to open it

### Requirement: Group meetings by week
The Notes surface SHALL group listed meetings into sections by calendar week, ordered newest week first, keeping meetings most recent first within a week. Each section header SHALL show a relative label for the current week ("This Week") and the previous week ("Last Week"), a date range for older weeks, and the week number as a secondary detail.

#### Scenario: Meetings group into weekly sections
- **WHEN** the Notes surface lists meetings that fall in different calendar weeks
- **THEN** each week is a separate section, ordered newest week first, with meetings most recent first inside it

#### Scenario: The current and previous weeks are labeled
- **WHEN** a section holds meetings from the week containing today or the week before it
- **THEN** its header reads "This Week" or "Last Week" and still shows the week's date range and week number

#### Scenario: Older weeks show a date range
- **WHEN** a section holds meetings from a week older than the previous week
- **THEN** its header shows the week's date range and week number

### Requirement: Filter meetings by search
The Notes surface SHALL provide a search field that filters the listed meetings by title and platform, case-insensitively, and SHALL show a no-results state when no meeting matches the search.

#### Scenario: Search filters the list
- **WHEN** the user types text into the Notes search field
- **THEN** only meetings whose title or platform contains that text, ignoring case, remain listed

#### Scenario: No matches shows a no-results state
- **WHEN** a search matches no meeting
- **THEN** the Notes surface shows a no-results state rather than an empty list

### Requirement: Live list refresh with the app's summarization
The Notes surface and the app SHALL share one summarization coordinator, so the list's summary status and its status banner reflect the same runs the app performs. The Notes list SHALL refresh automatically when an automatic (session-end or backfill) summarization completes and when a newly captured transcript is saved, so a summary or a new meeting appears without a manual refresh.

#### Scenario: An automatic summary appears without a manual refresh
- **WHEN** an automatic summarization completes while the Notes surface is open
- **THEN** the summarized meeting's row updates to show a summary exists, without the user pressing Refresh

#### Scenario: A newly captured meeting appears without a manual refresh
- **WHEN** capture saves a new transcript
- **THEN** the Notes list includes the new meeting without the user pressing Refresh

#### Scenario: The status banner reflects the app's summarization
- **WHEN** the app runs a summarization outside the Notes surface, such as on session end or during backfill
- **THEN** the Notes status banner reflects that run's progress and outcome

### Requirement: Prefer the generated meeting title
When a meeting has a summary, the Notes surface SHALL display the summary's generated title in place of the transcript's file-derived identifier. When no summary exists, or the generated title is empty or a generic label, the Notes surface SHALL fall back to the file-derived title.

#### Scenario: A summarized meeting shows its generated title
- **WHEN** a listed meeting has a summary whose title is a usable, non-generic title
- **THEN** the row shows that generated title instead of the file-derived identifier

#### Scenario: Without a summary the file-derived title is shown
- **WHEN** a listed meeting has no summary
- **THEN** the row shows the title derived from the transcript file name

#### Scenario: A generic generated title is ignored
- **WHEN** a summarized meeting's generated title is empty or a generic label
- **THEN** the row falls back to the file-derived title rather than showing a generic label

### Requirement: Obsidian-native note format
Steno SHALL write each meeting note as a Markdown file named
`YYYY-MM-DD <Title>.md` with a YAML frontmatter block recording the meeting
title, date, platform, the source transcript filename, and the people who took
part, followed by the rendered summary body. The people field SHALL be omitted
when no participants are known, and exactly one note SHALL be kept per transcript.
A note SHALL never overwrite a note that belongs to a different transcript: when the
preferred filename and its time-suffixed form are both taken by other transcripts'
notes, Steno SHALL keep probing (a numeric suffix) until a free path is found. Note
writes SHALL be atomic, so a reader never observes a partially written note.

#### Scenario: Note is written with frontmatter
- **WHEN** a summary is written for a transcript
- **THEN** the note file is named with the meeting date and title, and its frontmatter records the title, date, platform, source transcript filename, and people

#### Scenario: People omitted when there are none
- **WHEN** a summary has no participants
- **THEN** the note frontmatter has no people field

#### Scenario: Same-day title collision is disambiguated
- **WHEN** two different meetings on the same day would produce the same note filename
- **THEN** the second note is given a time suffix so both notes are kept

#### Scenario: A third same-title note in the same minute is still kept
- **WHEN** a third different transcript would produce a filename whose base and time-suffixed forms are both already taken by other transcripts' notes
- **THEN** the third note is written to a further-disambiguated path and neither existing note is overwritten

#### Scenario: One note per transcript on re-summarize
- **WHEN** a transcript is re-summarized and its title changes
- **THEN** the earlier note file for that transcript is replaced rather than left as a duplicate

### Requirement: Find a note by its transcript source
Steno SHALL determine whether a transcript has a note, and locate that note, by
matching the transcript filename against the `source` recorded in each note's
frontmatter, because the note filename is not derivable from the transcript.

#### Scenario: Status reflects a matching note
- **WHEN** a note's frontmatter source matches a listed transcript
- **THEN** that meeting's row indicates a summary exists

#### Scenario: No matching note
- **WHEN** no note's frontmatter source matches a listed transcript
- **THEN** that meeting's row indicates no summary exists

#### Scenario: Open resolves the matched note
- **WHEN** the user opens a listed meeting's summary
- **THEN** the note whose frontmatter source matches the transcript is opened

### Requirement: Notes storage destination
Steno SHALL write and read notes in a chosen Obsidian vault when one is
configured, placing them in a `Steno` subfolder of the vault, and SHALL otherwise
use its own summaries folder. A change to the destination SHALL take effect for
notes written and read afterward.

#### Scenario: Vault destination
- **WHEN** a notes vault is configured
- **THEN** notes are written under the vault's Steno subfolder

#### Scenario: Default destination
- **WHEN** no notes vault is configured
- **THEN** notes are written in Steno's own summaries folder

#### Scenario: Change takes effect
- **WHEN** the user changes the notes destination
- **THEN** notes written and read afterward use the new location

### Requirement: Filter meetings by time window
The Notes surface SHALL provide a time-window filter with the options This Week,
This Month, and All, defaulting to All. The filter SHALL narrow the listed
meetings to those whose start time falls in the selected window before the weekly
grouping and any search are applied. When a window other than All hides every
meeting and no search is active, the Notes surface SHALL show a distinct empty
state that names the window rather than a blank list.

#### Scenario: This Week narrows the list
- **WHEN** the user selects This Week
- **THEN** only meetings whose start time falls in the calendar week containing today remain listed

#### Scenario: This Month narrows the list
- **WHEN** the user selects This Month
- **THEN** only meetings whose start time falls in the calendar month containing today remain listed

#### Scenario: All shows every meeting
- **WHEN** the user selects All
- **THEN** every recorded meeting is listed, as before

#### Scenario: A window that hides everything shows a labeled empty state
- **WHEN** the selected window hides every meeting and no search is active
- **THEN** the Notes surface shows an empty state that names the window and points at All, rather than a blank list

### Requirement: Show meeting counts
The Notes surface SHALL show a stat line above the list with the total number of
meetings currently shown, after the time window and any search are applied, and
SHALL show the number of meetings in each weekly section on that section's header.

#### Scenario: The stat line reflects the shown meetings
- **WHEN** the Notes surface lists meetings under the current window and search
- **THEN** a stat line above the list shows the total number of meetings currently shown

#### Scenario: Each week header shows its meeting count
- **WHEN** a weekly section lists one or more meetings
- **THEN** that section's header shows how many meetings it contains

### Requirement: Efficient meeting context derivation
Deriving a listed meeting's context (its title, platform, date, and duration) for the
Notes list SHALL NOT require reading the transcript body when the value was persisted at
capture time. The meeting duration SHALL be persisted alongside the transcript when the
session is finalized, and the Notes list SHALL use that persisted duration rather than
recomputing it from the transcript body on every refresh. When no persisted duration is
available (a transcript captured before this behavior, or one whose sidecar lacks it),
Steno SHALL fall back to deriving the duration from the transcript, so no meeting loses
its duration.

#### Scenario: Duration comes from the persisted value
- **WHEN** a meeting captured with a persisted duration is listed and the list refreshes
- **THEN** its duration is read from the persisted value without reading the transcript body

#### Scenario: Fallback for a transcript without a persisted duration
- **WHEN** a listed meeting has no persisted duration
- **THEN** Steno derives the duration from the transcript as before, so the meeting still shows its length when one can be determined

#### Scenario: Persisted duration matches the captured span
- **WHEN** a session with timestamped captions is finalized
- **THEN** the persisted duration equals the span from the first to the last caption timestamp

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

