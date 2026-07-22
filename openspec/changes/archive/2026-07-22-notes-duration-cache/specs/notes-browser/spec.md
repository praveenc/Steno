## ADDED Requirements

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
