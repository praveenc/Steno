## MODIFIED Requirements

### Requirement: Summarization attempt logging
Steno SHALL append one record per summarization attempt to a durable log at every
terminal outcome of the pipeline (success, failure, skip, and not-configured), so
a user can see whether and why any transcript was summarized. Each record SHALL
include the time, the transcript file name, the provider family and model, the
outcome, a short detail for failures and skips, the written note file name on
success, and the elapsed time. Logging SHALL be best-effort and SHALL NOT block,
delay, or fail summarization or capture under any error, and SHALL NOT record
transcript content.
Before an append, a log at or over 1 MB (1,048,576 bytes) SHALL be renamed to `summarization.1.jsonl`, replacing an older copy, and a new log SHALL be started, so exactly one old copy is kept and no record is split between the two files.

#### Scenario: A successful attempt is logged
- **WHEN** the pipeline summarizes a transcript successfully
- **THEN** one record with a success outcome and the written note file name is appended to the log

#### Scenario: A failed attempt is logged with a reason
- **WHEN** the provider fails
- **THEN** one record with a failure outcome and a short reason is appended to the log, and no summary file is written

#### Scenario: A skipped attempt is logged
- **WHEN** a transcript is below the configured minimum length
- **THEN** one record with a skipped outcome is appended to the log

#### Scenario: Logging never breaks the pipeline
- **WHEN** the log cannot be written
- **THEN** summarization and capture proceed unaffected

#### Scenario: A full log rotates
- **WHEN** an attempt is logged while the log is at or over 1 MB
- **THEN** the log is renamed to `summarization.1.jsonl`, replacing any older copy, and the record starts a new log
