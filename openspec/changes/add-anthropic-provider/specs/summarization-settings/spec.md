## MODIFIED Requirements

### Requirement: Provider selection
The Settings surface SHALL let the user select the summarization provider among Amazon Bedrock (signed with SigV4), Anthropic (authenticated with an API key against the Anthropic Messages API), and the local kiro-cli login, with Amazon Bedrock as the default.
Selecting a provider SHALL set its family, endpoint, authentication scheme, default model, and key reference together and persist them, so no provider is ever left with another provider's endpoint or credential pointer.
Selecting Anthropic SHALL set the Anthropic Messages family, the `https://api.anthropic.com/v1` endpoint, the `x-api-key` authentication scheme, and a default Claude model, and SHALL point the key reference at the stored Keychain key when one is present and otherwise at the `ANTHROPIC_API_KEY` environment variable.
Selecting the kiro-cli provider SHALL require no key or credential entry.
The picker SHALL report the configured provider when it is Amazon Bedrock, Anthropic, or kiro-cli; any other configured family SHALL read as Amazon Bedrock so the picker always shows a valid selection.
The selection SHALL persist to the settings file and take effect on the next summarization.

#### Scenario: Amazon Bedrock is the default provider
- **WHEN** the user has never changed the provider
- **THEN** Settings shows Amazon Bedrock (SigV4) as the active provider

#### Scenario: Selecting kiro-cli requires no key
- **WHEN** the user selects the local kiro-cli provider
- **THEN** the selection persists and Settings requires no key entry for it

#### Scenario: Selecting Bedrock restores the SigV4 default
- **WHEN** the user selects Amazon Bedrock after having selected kiro-cli
- **THEN** the settings return to the SigV4 Bedrock runtime provider and its default endpoint and model

#### Scenario: Selecting Anthropic configures the Messages API with an API key
- **WHEN** the user selects Anthropic
- **THEN** the settings hold the Anthropic Messages family, the `https://api.anthropic.com/v1` endpoint, the `x-api-key` authentication scheme, the default Claude model, and a key reference to the Keychain key if one is stored or otherwise to the `ANTHROPIC_API_KEY` environment variable, and the selection survives a reload

#### Scenario: Anthropic reads back as the selected provider
- **WHEN** the settings hold the Anthropic Messages family
- **THEN** the picker shows Anthropic as the selected provider rather than Amazon Bedrock

#### Scenario: A saved key is used by the Anthropic provider
- **WHEN** Anthropic is selected, a key has been saved to the Keychain, and a summarization runs
- **THEN** the request is sent to the Anthropic Messages endpoint with that key in the `x-api-key` header and no key value is written to the settings file

#### Scenario: Switching to Anthropic and back preserves the AWS profile
- **WHEN** the user has set an AWS profile, selects Anthropic, and then selects Amazon Bedrock again
- **THEN** the previously set AWS profile is restored

### Requirement: Removing a stored key
The Settings surface SHALL let the user remove a Keychain-stored key, after which the app SHALL revert the key reference to the active provider's default: the `ANTHROPIC_API_KEY` environment variable for Anthropic, and the remembered AWS profile for Amazon Bedrock.

#### Scenario: Removing a stored key clears it and reverts the reference
- **WHEN** the user removes the stored key in Settings while Amazon Bedrock is selected
- **THEN** the Keychain item is deleted and the settings key reference reverts to the remembered AWS profile

#### Scenario: Removing a stored key under Anthropic reverts to the environment variable
- **WHEN** the user removes the stored key in Settings while Anthropic is selected
- **THEN** the Keychain item is deleted and the settings key reference reverts to the `ANTHROPIC_API_KEY` environment variable, so Settings shows either that variable or no key configured

## ADDED Requirements

### Requirement: Anthropic model list
The Settings surface SHALL offer a curated list of current Claude models when Anthropic is the selected provider, with the default model listed first, and SHALL keep the Custom entry available for a model identifier that is not listed.

#### Scenario: Anthropic offers its own model list
- **WHEN** Anthropic is the selected provider and the model picker loads
- **THEN** the picker lists the curated Claude models with the default model first, and none of the Bedrock inference-profile identifiers

#### Scenario: Selecting Anthropic resets the model to the Anthropic default
- **WHEN** the user selects Anthropic after having used another provider
- **THEN** the model becomes the Anthropic default and appears as the picker's selection
