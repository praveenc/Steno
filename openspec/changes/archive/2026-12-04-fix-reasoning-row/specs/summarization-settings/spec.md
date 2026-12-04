## MODIFIED Requirements

### Requirement: Read-only provider configuration display
The Settings surface SHALL display the active endpoint and reasoning effort as read-only values, so the user can see how summaries will be produced while endpoint and authentication editing remain deferred. The model identifier is editable, covered by the editable model requirement.
The reasoning effort SHALL be shown only when the configured provider family sends it with its request, and MUST be hidden otherwise, so the display never describes a setting with no effect.

#### Scenario: Displays the active provider configuration
- **WHEN** the user opens Settings and the configured provider sends the reasoning effort
- **THEN** the active endpoint and reasoning effort are shown as read-only values

#### Scenario: Hides the reasoning effort for a provider that does not send it
- **WHEN** the user opens Settings and the configured provider is Amazon Bedrock (SigV4), Anthropic (API key), or Kiro CLI (local login)
- **THEN** the active endpoint is shown as a read-only value and no reasoning effort is shown
