## MODIFIED Requirements

### Requirement: Transcript file output
Each capture session SHALL be written to a single plain-text file in a dedicated capture directory, named with the platform, the meeting identifier, and the session start timestamp, so a later processing stage can find and consume it. Updates to the transcript file SHALL be atomic: the file path SHALL always resolve to a complete transcript, either the previous full state or the new full state, and SHALL NOT be observable in a partially written state, so an interrupted write never corrupts the transcript.

#### Scenario: Session start creates one file
- **WHEN** a capture session begins
- **THEN** Steno creates exactly one transcript file named for the platform, meeting identifier, and session start time

#### Scenario: Lines append in order
- **WHEN** the session is active and new transcript text is captured
- **THEN** Steno appends that text to the session's single file in the order it was captured

#### Scenario: An update to shorter content leaves no stale remainder
- **WHEN** the deduplicated transcript is rewritten to content shorter than what is already on disk
- **THEN** the file contains exactly the new content with no leftover bytes from the previous longer state

#### Scenario: A reader never sees a partial transcript
- **WHEN** the transcript is updated while another process reads the file by path
- **THEN** the reader observes either the complete previous transcript or the complete new transcript, never a mix of both
