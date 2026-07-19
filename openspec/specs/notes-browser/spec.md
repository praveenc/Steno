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

