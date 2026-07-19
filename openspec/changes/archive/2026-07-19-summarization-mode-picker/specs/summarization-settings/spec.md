## MODIFIED Requirements

### Requirement: Summarization controls
The Settings surface SHALL let the user choose how summaries are produced through a single control offering three modes: off (never summarize), manual (summarize only on demand from the Notes tab), and automatic (summarize every meeting when it ends). The choice SHALL persist to the settings file as the underlying enablement and automatic-on-end values.

#### Scenario: Toggling enablement persists
- **WHEN** the user toggles summarization off and the settings are reloaded
- **THEN** summarization is recorded as disabled

#### Scenario: Toggling automatic-on-end persists
- **WHEN** the user toggles automatic summarization on session end off and the settings are reloaded
- **THEN** automatic summarization on session end is recorded as disabled

#### Scenario: Off mode disables summarization
- **WHEN** the user selects the off mode and the settings are reloaded
- **THEN** summarization is recorded as disabled

#### Scenario: Manual mode summarizes on demand only
- **WHEN** the user selects the manual mode and the settings are reloaded
- **THEN** summarization is recorded as enabled and automatic summarization on session end is recorded as disabled

#### Scenario: Automatic mode summarizes on session end
- **WHEN** the user selects the automatic mode and the settings are reloaded
- **THEN** summarization is recorded as enabled and automatic summarization on session end is recorded as enabled
