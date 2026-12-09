# notes-browser Specification

## Purpose
The notes-browser capability defines the meeting list: how recorded transcripts are listed, grouped by week, filtered by time window, search, or missing summary, and shown with their summary status.
It lets the user summarize a meeting, open its transcript or note, and see summarization progress without leaving the list.
It also defines the Obsidian-native note format, how a note is found from its transcript, and where notes are stored.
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
A successful run SHALL update the meeting's row to its summary-ready state, and no status bar SHALL be left on screen after a run finishes.

#### Scenario: Progress while summarizing
- **WHEN** a summarization is running
- **THEN** the row being summarized shows a running indicator and a "Summarizing" label

#### Scenario: Success is visible with a way to open the summary
- **WHEN** a summarization finishes and writes a summary
- **THEN** the meeting's row shows its summary-ready control, which opens the summary

#### Scenario: A finished run leaves no status bar
- **WHEN** a summarization finishes, is skipped, or its banner is dismissed
- **THEN** no summarization status bar remains above the list

### Requirement: Summarization banners in Notes
A failed summarization SHALL show a banner above the list with the failure reason.
A summarization that cannot run because no provider is configured SHALL show a banner saying a provider key or sign-in is needed, with a control that opens the AI Provider section of the in-window Settings page.
The user SHALL be able to dismiss either banner; a later failure SHALL show again.

#### Scenario: Failure is visible
- **WHEN** a summarization fails
- **THEN** the Notes surface shows a banner with a failure message that includes the reason

#### Scenario: Missing key is visible
- **WHEN** a summarization cannot run because no provider key is configured
- **THEN** the Notes surface shows a banner saying a provider key must be added

#### Scenario: Open Settings from the provider banner
- **WHEN** the provider banner shows and the user presses Open Settings
- **THEN** the main window shows the Settings page with the AI Provider section selected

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
Steno SHALL write each meeting note as a Markdown file named `YYYY-MM-DD <Title>.md` with a YAML frontmatter block recording the meeting title, date, platform, the source transcript filename, and the people who took part, followed by the rendered summary body.
The people field SHALL be omitted when no participants are known, and exactly one note SHALL be kept per transcript.

#### Scenario: Note is written with frontmatter
- **WHEN** a summary is written for a transcript
- **THEN** the note file is named with the meeting date and title, and its frontmatter records the title, date, platform, source transcript filename, and people

#### Scenario: People omitted when there are none
- **WHEN** a summary has no participants
- **THEN** the note frontmatter has no people field

#### Scenario: One note per transcript on re-summarize
- **WHEN** a transcript is re-summarized and its title changes
- **THEN** the earlier note file for that transcript is replaced rather than left as a duplicate

### Requirement: Safe note writes
A note SHALL never overwrite a note that belongs to a different transcript: when the preferred filename and its time-suffixed form are both taken by other transcripts' notes, Steno SHALL keep probing (a numeric suffix) until a free path is found.
Note writes SHALL be atomic, so a reader never observes a partially written note.

#### Scenario: Same-day title collision is disambiguated
- **WHEN** two different meetings on the same day would produce the same note filename
- **THEN** the second note is given a time suffix so both notes are kept

#### Scenario: A third same-title note in the same minute is still kept
- **WHEN** a third different transcript would produce a filename whose base and time-suffixed forms are both already taken by other transcripts' notes
- **THEN** the third note is written to a further-disambiguated path and neither existing note is overwritten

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
The Library sidebar items SHALL be the time-window filter: All Meetings, This Week, and This Month, defaulting to All Meetings on the first launch and restoring the last selection on relaunch.
The filter SHALL narrow the listed meetings to those whose start time falls in the selected window before the weekly grouping and any search are applied.

#### Scenario: This Week narrows the list
- **WHEN** the user selects This Week
- **THEN** only meetings whose start time falls in the calendar week containing today remain listed

#### Scenario: This Month narrows the list
- **WHEN** the user selects This Month
- **THEN** only meetings whose start time falls in the calendar month containing today remain listed

#### Scenario: All shows every meeting
- **WHEN** the user selects All Meetings
- **THEN** every recorded meeting is listed, as before

### Requirement: Empty time window state
When a window other than All Meetings hides every meeting and no search is active, the Notes surface SHALL show a distinct empty state that names the window and points at All Meetings rather than a blank list.

#### Scenario: A window that hides everything shows a labeled empty state
- **WHEN** the selected window hides every meeting and no search is active
- **THEN** the Notes surface shows an empty state that names the window and points at All Meetings, rather than a blank list

### Requirement: Show meeting counts
The Notes surface SHALL show the number of meetings currently shown, after the Library item, any search, and the no-summary filter are applied, in the window subtitle, and SHALL show the number of meetings in each weekly section on that section's header.

#### Scenario: The stat line reflects the shown meetings
- **WHEN** the Notes surface lists meetings under the current Library item and search
- **THEN** the window subtitle shows the total number of meetings currently shown

#### Scenario: Each week header shows its meeting count
- **WHEN** a weekly section lists one or more meetings
- **THEN** that section's header shows how many meetings it contains

### Requirement: Notes stats strip
A stats strip pinned above the list SHALL show, for the meetings in the selected Library item and search, how many there are, their total and average known length, and how many have no summary.
Meetings with no known length SHALL count toward the meeting total but not toward the time figures, and the average SHALL read None when no meeting has a known length.

#### Scenario: The stats strip summarizes the selection
- **WHEN** the Notes surface lists meetings
- **THEN** the stats strip shows their count, total known length, average known length, and the number with no summary

### Requirement: Efficient meeting context derivation
Deriving a listed meeting's context (its title, platform, date, and duration) for the Notes list SHALL NOT require reading the transcript body when the value was persisted at capture time.
The meeting duration SHALL be persisted alongside the transcript when the session is finalized, and the Notes list SHALL use that persisted duration rather than recomputing it from the transcript body on every refresh.

#### Scenario: Duration comes from the persisted value
- **WHEN** a meeting captured with a persisted duration is listed and the list refreshes
- **THEN** its duration is read from the persisted value without reading the transcript body

#### Scenario: Persisted duration matches the captured span
- **WHEN** a session with timestamped captions is finalized
- **THEN** the persisted duration equals the span from the first to the last caption timestamp

### Requirement: Duration fallback without a persisted value
When no persisted duration is available (a transcript captured before this behavior, or one whose sidecar lacks it), Steno SHALL fall back to deriving the duration from the transcript, so no meeting loses its duration.

#### Scenario: Fallback for a transcript without a persisted duration
- **WHEN** a listed meeting has no persisted duration
- **THEN** Steno derives the duration from the transcript as before, so the meeting still shows its length when one can be determined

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
Each meeting row SHALL show one trailing control for its current summary state, a Summary control that opens the note when one exists or a Summarize control when not, plus a transcript preview button; the row SHALL show no overflow menu button.
Return and a double-click on the selected row SHALL run the same primary action as the trailing control.

#### Scenario: Meeting has no summary
- **WHEN** an unsummarized meeting row is shown
- **THEN** Summarize is the row's trailing control and the transcript preview remains available beside it

#### Scenario: Meeting has a summary
- **WHEN** a summarized meeting row is shown
- **THEN** opening the summary is the row's trailing control and Re-summarize and the transcript actions remain available from the context menu

#### Scenario: Keyboard primary action
- **WHEN** a row is selected and the user presses Return or double-clicks it
- **THEN** the summary opens when one exists, otherwise the meeting is summarized

### Requirement: Row context menu and accessibility actions
The row's native context menu SHALL offer every action: open the summary or summarize, re-summarize when a summary exists, Quick Look the transcript, and reveal the transcript in the Finder.
The same actions SHALL be available as accessibility actions.

#### Scenario: User does not use a pointer
- **WHEN** the user navigates a meeting row by keyboard or VoiceOver
- **THEN** every action available to a pointer user remains discoverable and operable

### Requirement: Recording row actions
The meeting Steno is recording SHALL show a Recording label in place of the summary control.
The recording row SHALL offer no summarize or re-summarize action from its row, its context menu, Return, a double-click, or an accessibility action, while its transcript preview and reveal stay available.

#### Scenario: The meeting being recorded is labeled, not summarizable
- **WHEN** the list shows the transcript of the meeting Steno is recording
- **THEN** its row shows a Recording label and no Summarize control, and its context menu, Return, and accessibility actions offer only Quick Look and reveal

#### Scenario: The recording row becomes summarizable when the meeting ends
- **WHEN** the recorded meeting ends and its transcript is saved
- **THEN** its row shows the summary control for its summary state, like any other meeting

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

### Requirement: Filter meetings with no summary
The stats strip's Meetings and No summary figures SHALL be one choice of which meetings the list shows: Meetings lists every meeting and No summary narrows the list to meetings with no summary, after the Library item and search are applied, dropping week sections left empty.
The chosen figure SHALL appear selected, and clicking either figure SHALL show its meetings; clicking the chosen one SHALL leave the list as it is.

#### Scenario: Turning on the filter
- **WHEN** the user clicks the No summary figure
- **THEN** only meetings without a summary remain listed, weeks with none are dropped, No summary appears selected and Meetings does not, and the subtitle reads "N meetings with no summary"

#### Scenario: Turning off the filter
- **WHEN** No summary is chosen and the user clicks the Meetings figure
- **THEN** every meeting in the Library item and search is listed again, and Meetings appears selected

### Requirement: No-summary filter reset and counts
Choosing a Library item SHALL show every meeting in it.
While No summary is chosen, the window subtitle SHALL say the count is of meetings with no summary.
The stats strip figures SHALL keep counting the full selection while the filter is on, so they do not change when it toggles.

#### Scenario: A Library choice shows every meeting
- **WHEN** No summary is chosen and the user chooses All Meetings, This Week, or This Month in the sidebar
- **THEN** every meeting in that item is listed and Meetings appears selected

#### Scenario: Stats hold still
- **WHEN** the user toggles the filter
- **THEN** the stats strip's figures do not change

### Requirement: Recording meeting in the list
The Notes surface SHALL recognize the meeting Steno is recording by its transcript file, and SHALL title its row with the live session's captured title when that title is real, so the row matches the capture status capsule instead of showing the file's meeting identifier.
The stats strip's No summary figure and the no-summary filter SHALL NOT count or list the meeting being recorded, because it cannot have a summary yet.

#### Scenario: The row carries the live title
- **WHEN** Steno is recording a meeting titled "Q4 planning with platform leads" whose transcript file is named by meeting identifier "m-1"
- **THEN** the list row for that transcript reads "Q4 planning with platform leads"

#### Scenario: The live meeting is not a meeting with no summary
- **WHEN** Steno is recording a meeting and the user views the stats strip or turns on the No summary filter
- **THEN** the No summary figure does not count it and the filtered list does not show it

#### Scenario: A session that captured nothing leaves no row
- **WHEN** Steno was recording a meeting that ends without a single caption line, so its empty transcript file is removed
- **THEN** the list no longer shows a row for it, without the user pressing Refresh

