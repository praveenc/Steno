## ADDED Requirements

### Requirement: Notes storage setup step
The setup flow SHALL include a step, before completion, that lets the user store
notes in an Obsidian vault or keep them in Steno's own folder, SHALL show the
current destination, and SHALL persist the choice to the same settings used by
the Settings surface.

#### Scenario: Choosing a vault persists
- **WHEN** the user picks an Obsidian vault in the notes step and finishes
- **THEN** the chosen vault path is recorded in the settings file

#### Scenario: Keeping Steno's folder
- **WHEN** the user chooses to keep notes in Steno's folder
- **THEN** no vault path is recorded and notes use the default folder

#### Scenario: Current destination is shown
- **WHEN** the notes step is showing
- **THEN** it shows whether notes go to a vault or to Steno's folder
