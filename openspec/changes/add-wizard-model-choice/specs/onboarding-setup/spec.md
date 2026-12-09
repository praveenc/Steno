## ADDED Requirements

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
