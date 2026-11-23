## ADDED Requirements

### Requirement: Never summarize the meeting being recorded
The summarization pipeline SHALL NOT summarize the transcript of the meeting Steno is recording, whatever started the run (a list action, launch-time backfill, or a manual trigger), and SHALL record the attempt as skipped with the reason that the meeting is still being recorded, so no partial note is written for it.
The transcript SHALL be summarized normally once the session ends.

#### Scenario: Backfill during a meeting skips the live transcript
- **WHEN** launch-time backfill runs while a meeting is being recorded and that meeting's transcript has no note
- **THEN** Steno does not summarize it, writes no note for it, and logs it as skipped because it is still being recorded

#### Scenario: The live transcript is summarized after the meeting ends
- **WHEN** the recorded meeting's session ends and summarization runs for its transcript
- **THEN** Steno summarizes it like any saved transcript
