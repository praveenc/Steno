## MODIFIED Requirements

### Requirement: Active provider display name
The Settings surface SHALL show the active provider by name, so the user can see which provider will be used.
The name SHALL be the provider picker's label for the selected family: Amazon Bedrock (SigV4), Anthropic (API key), or Kiro CLI (local login).

#### Scenario: Bedrock endpoint reads as Amazon Bedrock
- **WHEN** the configured provider is Amazon Bedrock signed with SigV4
- **THEN** the Settings provider picker shows Amazon Bedrock (SigV4)

#### Scenario: Provider name follows the endpoint
- **WHEN** the user selects Anthropic, which sets the Anthropic Messages endpoint
- **THEN** the Settings provider picker shows Anthropic (API key)

#### Scenario: kiro-cli provider reads as Kiro CLI
- **WHEN** the local kiro-cli provider is selected
- **THEN** the Settings provider picker shows Kiro CLI (local login)
