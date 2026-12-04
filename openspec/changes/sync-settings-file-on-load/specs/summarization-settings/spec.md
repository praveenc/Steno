## MODIFIED Requirements

### Requirement: Summarization controls
The Settings surface SHALL let the user choose how summaries are produced through a single control offering three modes: off (never summarize), manual (summarize only on demand from the meeting list), and automatic (summarize every meeting when it ends). The choice SHALL persist to the settings file as the underlying enablement and automatic-on-end values. When loading changes a stored value (such as moving a provider's previous default model to the current one), Steno SHALL write the settings file at launch, so the file says what Steno uses; a file that does not decode SHALL be left as it is, since loading it turns summarization off and keeps it for inspection.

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

#### Scenario: A migrated model is written back
- **WHEN** Steno launches with a settings file whose model is a provider's previous default
- **THEN** the file holds the current default model that Settings shows and summaries use

#### Scenario: A damaged settings file is kept
- **WHEN** Steno launches with a summarization settings file that does not decode
- **THEN** summarization is off and the file is left byte for byte as it was
