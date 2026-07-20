## MODIFIED Requirements
### Requirement: Read-only provider configuration display
The Settings surface SHALL display the active endpoint and reasoning effort as read-only values, so the user can see how summaries will be produced while endpoint and authentication editing remain deferred. The model identifier is editable, covered by the editable model requirement.

#### Scenario: Displays the active provider configuration
- **WHEN** the user opens Settings
- **THEN** the active endpoint and reasoning effort are shown as read-only values

## ADDED Requirements
### Requirement: Editable model identifier
The Settings surface SHALL let the user edit the model identifier for the active provider and persist it on commit. An empty submission SHALL be ignored, leaving the current model unchanged. Selecting a different provider SHALL reset the model to the newly selected provider's default.

#### Scenario: Editing the model persists it
- **WHEN** the user edits the model identifier in Settings and commits, and the settings are reloaded
- **THEN** the new model identifier is recorded

#### Scenario: An empty model submission is ignored
- **WHEN** the user clears the model field and commits
- **THEN** the model identifier is left unchanged

### Requirement: Editable AWS profile
The Settings surface SHALL let the user edit the AWS profile used by the Amazon Bedrock (SigV4) provider and persist it. The chosen profile SHALL be remembered so that selecting the local kiro-cli provider and then selecting Amazon Bedrock again restores the profile rather than resetting it to the default. An empty profile SHALL mean the default or environment-provided AWS profile.

#### Scenario: Editing the AWS profile persists it
- **WHEN** the user edits the AWS profile in Settings and commits, and the settings are reloaded
- **THEN** the new AWS profile is recorded and used to resolve credentials for signing

#### Scenario: The AWS profile is preserved across a provider switch
- **WHEN** the user has set an AWS profile, selects the local kiro-cli provider, and then selects Amazon Bedrock again
- **THEN** the previously set AWS profile is restored

#### Scenario: An empty AWS profile means the default profile
- **WHEN** the user clears the AWS profile and commits
- **THEN** credentials resolve from the default or environment-provided AWS profile
