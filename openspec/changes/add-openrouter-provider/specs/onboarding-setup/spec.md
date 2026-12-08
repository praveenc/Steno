## MODIFIED Requirements

### Requirement: Notes storage setup step
The setup flow SHALL include a step, before completion, that lets the user store
notes in an Obsidian vault or keep them in Steno's own folder, SHALL show the
current destination, and SHALL persist the choice to the same settings used by
the Settings surface.
When no vault is chosen, the step SHALL show the path of the folder notes are written to, and SHALL show Steno's folder as the current choice rather than as a disabled button.

#### Scenario: Choosing a vault persists
- **WHEN** the user picks an Obsidian vault in the notes step and finishes
- **THEN** the chosen vault path is recorded in the settings file

#### Scenario: Keeping Steno's folder
- **WHEN** the user chooses to keep notes in Steno's folder
- **THEN** no vault path is recorded and notes use the default folder

#### Scenario: Current destination is shown
- **WHEN** the notes step is showing
- **THEN** it shows whether notes go to a vault or to Steno's folder

#### Scenario: Default folder path is shown on first run
- **WHEN** the notes step shows and no vault is set
- **THEN** it shows the default notes folder path (such as `~/.steno/summaries`) and marks Steno's folder as chosen
