# onboarding-setup Specification

## Purpose
The onboarding-setup capability defines the guided setup flow Steno shows on first launch.
It walks the user through granting Accessibility access, choosing a summarization provider, and choosing where notes are stored, then records completion so the flow does not return on later launches.
It also covers re-entering setup on demand and the flow's progress, transitions, and accessible states.

## Requirements

### Requirement: First-run setup presentation
Steno SHALL present a guided setup flow the first time it launches and SHALL NOT present it on later launches once the user finishes it. Completion state SHALL persist across launches in a settings file and SHALL default to not completed.

#### Scenario: First launch shows setup
- **WHEN** Steno launches with no stored setup-completion state
- **THEN** it presents the guided setup flow over the main window

#### Scenario: Later launch skips setup
- **WHEN** Steno launches after setup was completed
- **THEN** it does not present the setup flow and opens to the Notes surface

#### Scenario: Completion persists across relaunch
- **WHEN** the user finishes setup and the app relaunches
- **THEN** the setup flow is not shown again

### Requirement: Guided Accessibility step
The setup flow SHALL show whether Accessibility permission is granted, SHALL offer a control that opens the macOS Accessibility settings pane when it is not, and SHALL reflect a grant that happens during setup without a relaunch. The user SHALL be able to continue past this step even when permission is not yet granted, because watching resumes automatically once permission is granted later.

#### Scenario: Permission missing during setup
- **WHEN** Accessibility permission is not granted while the step is showing
- **THEN** the step shows a not-granted state and a control that opens the macOS Accessibility settings pane

#### Scenario: Permission granted during setup
- **WHEN** the user grants Accessibility permission while the step is showing and returns to Steno
- **THEN** the step reflects the granted state without a relaunch

#### Scenario: Continue without permission
- **WHEN** permission is not granted and the user continues past the step
- **THEN** setup proceeds and watching will resume automatically once permission is granted

### Requirement: Summarization setup step
The setup flow SHALL let the user choose how summaries are produced (off, manual, or automatic), choose the provider (Amazon Bedrock signed with SigV4, Anthropic with an API key, or the local kiro-cli login), and, for Amazon Bedrock and Anthropic, store a provider key in the Keychain or keep an already-resolved key source.
It SHALL reuse the same persisted settings and secure key storage as the Settings surface and SHALL NOT display any secret value.
Selecting kiro-cli SHALL require no key.

#### Scenario: Choosing a mode persists
- **WHEN** the user picks a summarization mode in setup and finishes
- **THEN** that mode is recorded in the settings file

#### Scenario: Saving a key in setup stores it in the Keychain
- **WHEN** the user enters a provider key in the summaries step
- **THEN** the key is written to the Keychain and no key value is written to the settings file

#### Scenario: Selecting kiro-cli needs no key
- **WHEN** the user selects the local kiro-cli provider in setup
- **THEN** the step requires no key entry

#### Scenario: Selecting Anthropic in setup offers key entry
- **WHEN** the user selects Anthropic in the summaries step
- **THEN** the step shows the key source and the key entry field, and a saved key is stored in the Keychain and referenced by the Anthropic configuration

### Requirement: Completion and re-entry
Finishing the setup flow SHALL mark setup complete and dismiss it, returning the user to the Notes surface. The Settings surface SHALL offer a control to run setup again, which SHALL re-present the flow and re-check the Accessibility grant, so a permission dropped by a re-signed reinstall can be restored without editing settings by hand. Re-running setup SHALL NOT wipe existing settings.

#### Scenario: Finishing dismisses and completes
- **WHEN** the user finishes setup
- **THEN** the flow is dismissed, setup is marked complete, and the Notes surface is shown

#### Scenario: Re-running setup from Settings
- **WHEN** the user chooses to run setup again from Settings
- **THEN** the setup flow is presented again and re-checks the Accessibility grant

#### Scenario: Re-running preserves settings
- **WHEN** the user runs setup again after having configured a provider and mode
- **THEN** the existing provider, key source, and mode remain unchanged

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

### Requirement: Branded setup hierarchy and progress
The setup sheet SHALL retain its existing five-step sequence while presenting the Steno mark, the current step title, and visible progress through the sequence.
The content area and footer controls SHALL remain positionally stable as the step changes.

#### Scenario: Setup step is shown
- **WHEN** any setup step appears
- **THEN** the sheet identifies Steno, names the current step, indicates progress through all five steps, and keeps navigation controls in a consistent location

### Requirement: Accessible setup transitions and states
Setup MAY use a short opacity and horizontal movement transition between steps when Reduce Motion is disabled.
When Reduce Motion is enabled, the step SHALL change without spatial movement.
Permission, configured, warning, and completion states SHALL use both an icon and a text label.

#### Scenario: User advances with standard motion
- **WHEN** Reduce Motion is disabled and the user advances or returns between setup steps
- **THEN** the content changes with a short non-bouncing transition while the sheet frame and footer remain stable

#### Scenario: User advances with reduced motion
- **WHEN** Reduce Motion is enabled and the user advances or returns between setup steps
- **THEN** the content changes without horizontal movement or continuous decorative animation

#### Scenario: Setup state is communicated
- **WHEN** setup shows missing or granted permission, provider configuration, notes destination, or completion
- **THEN** the state is understandable from its text and icon without depending only on color

### Requirement: Model choice in the setup wizard
The setup flow's summaries step SHALL let the user choose the model for the selected provider, with the same controls and the same persisted settings as the Settings surface.
For Amazon Bedrock it SHALL also show the AWS profile picker and the sign-in status.
For OpenRouter it SHALL also show the "Free models only" toggle.

#### Scenario: Choosing a model in setup persists
- **WHEN** the user picks a listed model in the summaries step
- **THEN** that model is recorded in the settings file and Settings shows the same model

#### Scenario: OpenRouter free filter in setup
- **WHEN** the user selects OpenRouter in the summaries step
- **THEN** the step shows the "Free models only" toggle and the model picker

#### Scenario: Bedrock profile in setup
- **WHEN** Amazon Bedrock is selected in the summaries step
- **THEN** the step shows the AWS profile picker and its sign-in status above the model picker
