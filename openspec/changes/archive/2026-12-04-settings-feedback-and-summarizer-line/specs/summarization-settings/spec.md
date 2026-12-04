## ADDED Requirements

### Requirement: Saved confirmation
Settings SHALL confirm each saved change in the window, because a change applies and saves at once with no Save button.
A "Saved" mark SHALL show beside the Settings section picker for two seconds after the last change on any tab, and SHALL NOT show when Steno writes a settings file back at launch.
Steno SHALL NOT post a system notification for a settings change.

#### Scenario: A change shows Saved
- **WHEN** the user changes any setting, for example steps the wait or picks a summary mode
- **THEN** "Saved" shows beside the section picker and hides two seconds after the last change

#### Scenario: Launch is quiet
- **WHEN** Steno launches and writes a migrated settings file back
- **THEN** no "Saved" mark shows

### Requirement: Summarizer named in Settings and the capture detail
Settings SHALL name the provider and model that write summaries in the Summaries section, as "Summaries are written by" followed by the provider's name and the model (a curated model by its label, any other by its identifier).
The capture detail view SHALL end with "Summarizing with" and the same provider and model, or "Summaries are off" when summarization is off.
Both SHALL read the settings the summarizer uses.

#### Scenario: The summarizer is named
- **WHEN** summarization uses Kiro CLI with the model claude-opus-5.5
- **THEN** Settings reads "Summaries are written by: Kiro CLI, claude-opus-5.5" and the capture detail reads "Summarizing with Kiro CLI, claude-opus-5.5"

#### Scenario: Summaries off
- **WHEN** summarization is off
- **THEN** the capture detail reads "Summaries are off"
