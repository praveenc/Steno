## ADDED Requirements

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
