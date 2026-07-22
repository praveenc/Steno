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

#### Scenario: Note is written with frontmatter
- **WHEN** a summary is written for a transcript
- **THEN** the note file is named with the meeting date and title, and its frontmatter records the title, date, platform, source transcript filename, and people

#### Scenario: People omitted when there are none
- **WHEN** a summary has no participants
- **THEN** the note frontmatter has no people field

#### Scenario: Same-day title collision is disambiguated
- **WHEN** two different meetings on the same day would produce the same note filename
- **THEN** the second note is given a time suffix so both notes are kept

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

