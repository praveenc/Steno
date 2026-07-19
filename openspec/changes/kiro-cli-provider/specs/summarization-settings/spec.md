## MODIFIED Requirements

### Requirement: Active key source visibility
The Settings surface SHALL show which key source is active (Keychain, a named environment variable, an AWS profile, the local kiro-cli login, or none) without displaying any secret value.

#### Scenario: Shows the Keychain as the source
- **WHEN** a key is stored in the Keychain
- **THEN** Settings indicates the key comes from the Keychain and shows no secret value

#### Scenario: Shows the environment variable as the source
- **WHEN** no Keychain key is stored and the configured environment variable holds a token
- **THEN** Settings indicates the key comes from that named environment variable and shows no secret value

#### Scenario: Shows the kiro-cli local login as the source
- **WHEN** the local kiro-cli provider is selected
- **THEN** Settings indicates authentication comes from the local kiro-cli login and shows no secret value

#### Scenario: Shows not configured
- **WHEN** neither a Keychain key nor the environment variable provides a token
- **THEN** Settings indicates no key is configured

### Requirement: Read-only provider configuration display
The Settings surface SHALL display the active endpoint, model, and reasoning effort as read-only values, so the user can see how summaries will be produced while richer editing remains deferred to onboarding-setup.

#### Scenario: Displays the active provider configuration
- **WHEN** the user opens Settings
- **THEN** the active endpoint, model, and reasoning effort are shown as read-only values

### Requirement: Active provider display name
The Settings surface SHALL show a friendly name for the active provider, derived from the provider family for the local kiro-cli provider and otherwise from the configured endpoint, so the user can see which provider will be used.

#### Scenario: Bedrock endpoint reads as Amazon Bedrock
- **WHEN** the configured endpoint is the Bedrock endpoint
- **THEN** Settings shows the provider as Amazon Bedrock

#### Scenario: Provider name follows the endpoint
- **WHEN** the configured endpoint host changes to another known provider
- **THEN** Settings shows that provider's name

#### Scenario: kiro-cli provider reads as Kiro CLI
- **WHEN** the local kiro-cli provider is selected
- **THEN** Settings shows the provider as Kiro CLI (local login)

## ADDED Requirements

### Requirement: Provider selection
The Settings surface SHALL let the user select the summarization provider between Amazon Bedrock (signed with SigV4) and the local kiro-cli login, with Amazon Bedrock as the default. Selecting the kiro-cli provider SHALL require no key or credential entry. The selection SHALL persist to the settings file and take effect on the next summarization.

#### Scenario: Amazon Bedrock is the default provider
- **WHEN** the user has never changed the provider
- **THEN** Settings shows Amazon Bedrock (SigV4) as the active provider

#### Scenario: Selecting kiro-cli requires no key
- **WHEN** the user selects the local kiro-cli provider
- **THEN** the selection persists and Settings requires no key entry for it

#### Scenario: Selecting Bedrock restores the SigV4 default
- **WHEN** the user selects Amazon Bedrock after having selected kiro-cli
- **THEN** the settings return to the SigV4 Bedrock runtime provider and its default endpoint and model
