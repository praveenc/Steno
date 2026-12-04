## MODIFIED Requirements

### Requirement: Summarization controls
The Settings surface SHALL let the user choose how summaries are produced through a single control offering three modes: off (never summarize), manual (summarize only on demand from the meeting list), and automatic (summarize every meeting when it ends). The choice SHALL persist to the settings file as the underlying enablement and automatic-on-end values. In manual mode Steno SHALL NOT summarize any meeting without a user action, including at launch. In off mode every Summarize control (the meeting row's Summarize button and context menu item, Re-summarize, the row's accessibility actions, the capture popover's Summarize, and the menu bar's Summarize Last Transcript) SHALL be disabled or withheld, with help text saying summaries are off in Settings, while opening an existing summary SHALL keep working. When loading changes a stored value (such as moving a provider's previous default model to the current one), Steno SHALL write the settings file at launch, so the file says what Steno uses; a file that does not decode SHALL be left as it is, since loading it turns summarization off and keeps it for inspection.

#### Scenario: Toggling enablement persists
- **WHEN** the user toggles summarization off and the settings are reloaded
- **THEN** summarization is recorded as disabled

#### Scenario: Toggling automatic-on-end persists
- **WHEN** the user toggles automatic summarization on session end off and the settings are reloaded
- **THEN** automatic summarization on session end is recorded as disabled

#### Scenario: Off mode disables summarization
- **WHEN** the user selects the off mode and the settings are reloaded
- **THEN** summarization is recorded as disabled

#### Scenario: Off mode disables the Summarize controls
- **WHEN** summarization is off
- **THEN** every Summarize and Re-summarize control is disabled with help text saying summaries are off, and Open Summary still opens an existing note

#### Scenario: Manual mode summarizes on demand only
- **WHEN** the user selects the manual mode and the settings are reloaded
- **THEN** summarization is recorded as enabled and automatic summarization on session end is recorded as disabled

#### Scenario: Manual mode never summarizes without a user action
- **WHEN** summarization is in manual mode and Steno launches or a meeting ends
- **THEN** Steno summarizes nothing until the user asks for a summary

#### Scenario: Automatic mode summarizes on session end
- **WHEN** the user selects the automatic mode and the settings are reloaded
- **THEN** summarization is recorded as enabled and automatic summarization on session end is recorded as enabled

#### Scenario: A migrated model is written back
- **WHEN** Steno launches with a settings file whose model is a provider's previous default
- **THEN** the file holds the current default model that Settings shows and summaries use

#### Scenario: A damaged settings file is kept
- **WHEN** Steno launches with a summarization settings file that does not decode
- **THEN** summarization is off and the file is left byte for byte as it was
