## ADDED Requirements
### Requirement: Reveal summarization logs
The Settings surface SHALL provide a control that reveals the summarization log
in Finder, so the user can inspect summarization attempts and failures.

#### Scenario: Revealing the log
- **WHEN** the user activates the reveal-logs control in Settings
- **THEN** Steno reveals the summarization log file in Finder, or its containing folder when no log has been written yet
