## ADDED Requirements

### Requirement: Meeting header in the summarization request
Steno SHALL send the transcript to the provider after a meeting header with the meeting title, platform, and start date and time, one per line.
When the meeting's duration is known and is at least one minute, the header SHALL also carry a `Duration:` line, formatted as the meeting list formats it (for example "45m" or "1h 05m").
When the duration is unknown or shorter than one minute, the header SHALL NOT carry a `Duration:` line.
The instruction SHALL ask for the Appendix's meeting metadata from the meeting header or the transcript, so the model can report a duration it was given.

#### Scenario: Known duration is sent
- **WHEN** Steno summarizes a meeting whose duration is known to be 65 minutes
- **THEN** the request's meeting header carries the line `Duration: 1h 05m` before the transcript

#### Scenario: Unknown duration is omitted
- **WHEN** Steno summarizes a meeting whose duration is unknown
- **THEN** the request's meeting header carries the title, platform, and date lines and no `Duration:` line

#### Scenario: Sub-minute duration is omitted
- **WHEN** Steno summarizes a meeting whose known duration is under one minute
- **THEN** the request's meeting header carries no `Duration:` line
