## ADDED Requirements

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
